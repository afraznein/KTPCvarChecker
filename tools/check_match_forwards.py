#!/usr/bin/env python3
"""Source invariants for the KTPMatchHandler forwards this plugin consumes (v7.47).

  * The forwards come from ktp_matchhandler.inc, and every public handler here
    matches its `forward` line exactly. A hand-declared handler compiles against
    any signature, so a reordered or added parameter would be read silently wrong.
  * ktp_match_aborted exists. KTPMatchHandler fires it, not ktp_match_end, on
    .forcereset, a 2nd-half .cancel and an abandoned pending half; without it the
    net-slice flush keeps running under the dead match id until the map changes.
    It stops the task, flushes only if a live half was being sliced (otherwise
    ktp_half_end already closed that half), writes the boundary line, and clears
    the match id and half -- for every reason, never a list, because the handler
    adds reasons (abandoned_ot) without changing the signature.
  * ktp_match_end flushes under the same gate (v7.50): the handler also fires it
    from the next map's plugin_cfg, after the half's task died with the map.
    Both gate on gb_netHalfLive, never on the flush task existing. Only
    ktp_match_start sets it; ktp_half_end, ktp_match_end, ktp_match_aborted and
    plugin_init (which re-runs per map) clear it.
  * ktp_match_start re-queries hud_takesshots for every settled player, so the
    competitive-only check does not wait for the standard rotation after go-live.
  * ktp_half_end clears the half after its flush and boundary lines (v7.49), so
    lines written at halftime are not labelled half 1; the match id is kept.
  * fn_netsnap_note compares the truncated copy it stores, never the full answer
    (v7.49): a value longer than the slot never equals its copy and logged a
    "change" on every poll.
  * The engine files a disconnect under the last flush's label (v7.51). So
    ktp_match_start relabels to the live half right after the prelive flush, and
    every closing flush (ktp_half_end, and the gated ones in ktp_match_end and
    ktp_match_aborted) is followed by `ktp_net_label - -`.
  * gs_enforcing_cvar stays gone. It was set one frame after the response it was
    meant to skip, so it only ever swallowed another plugin's query response.

Each rule carries a mutation that must fail it.

    python3 tools/check_match_forwards.py [--sma ktp_cvar.sma] [--inc include/ktp_matchhandler.inc]
"""
from __future__ import annotations

import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_interp_pairing import body_of, strip_comments  # noqa: E402

FORWARDS = ("ktp_match_start", "ktp_half_end", "ktp_match_end", "ktp_match_aborted")


def norm(sig: str) -> str:
    return re.sub(r"\s+", " ", sig).strip()


def forward_sigs(inc: str) -> dict[str, str]:
    out = {}
    for m in re.finditer(r"^forward\s+(\w+)\s*\(([^)]*)\)\s*;", inc, re.M):
        out[m.group(1)] = norm(m.group(2))
    return out


def public_sig(src: str, name: str) -> str | None:
    m = re.search(r"^public\s+" + re.escape(name) + r"\s*\(([^)]*)\)", src, re.M)
    return norm(m.group(1)) if m else None


CLEAR_LABEL = 'server_cmd("ktp_net_label - -")'


def label_cleared_after(body: str, flush: str) -> bool:
    f = body.find(flush)
    return f >= 0 and body.find(CLEAR_LABEL, f) > f


def live_half_gate(src: str, name: str) -> list[str]:
    out = []
    body = body_of(src, name)
    if "remove_task(TASK_NETFLUSH_MINUTE)" not in body:
        out.append(f"{name} does not stop the flush task")
    if "task_exists(TASK_NETFLUSH_MINUTE)" in body:
        out.append(f"{name} reads the flush task as a live half")
    guard = re.search(r"if\s*\(\s*gb_netHalfLive\s*\)\s*\{(.*?)\}", body, re.S)
    if not guard:
        out.append(f"{name} does not gate its flush on gb_netHalfLive")
        return out
    inner = guard.group(1)
    if not re.search(r'server_cmd\("ktp_net_flush %s %d",\s*matchId,\s*gi_netHalf\)', inner):
        out.append(f"{name} sends no final flush for the live half")
    if not label_cleared_after(inner, "ktp_net_flush"):
        out.append(f"{name} leaves the engine label on the closed half")
    if not re.search(r"gb_netHalfLive\s*=\s*false", body):
        out.append(f"{name} does not clear gb_netHalfLive")
    if "ktp_net_flush" in body.replace(guard.group(0), ""):
        out.append(f"{name} flushes outside the live-half guard")
    return out


def live_half_flag(src: str) -> list[str]:
    out = []
    code = strip_comments(src)
    setters = [f for f in re.findall(r"^(?:public|stock)\s+(?:\w+:)?(\w+)\s*\(", code, re.M)
               if re.search(r"gb_netHalfLive\s*=\s*true", body_of(src, f))]
    if setters != ["ktp_match_start"]:
        out.append(f"gb_netHalfLive is set in {setters or 'no function'}, not only ktp_match_start")
    for name in ("plugin_init", "ktp_half_end"):
        if not re.search(r"gb_netHalfLive\s*=\s*false", body_of(src, name)):
            out.append(f"{name} does not clear gb_netHalfLive")
    return out


def problems(src: str, inc: str) -> list[str]:
    out = []
    code = strip_comments(src)
    if not re.search(r"^#include\s*<ktp_matchhandler>", code, re.M):
        out.append("ktp_matchhandler.inc is not included")

    fwd = forward_sigs(inc)
    for name in FORWARDS:
        if name not in fwd:
            out.append(f"include declares no forward {name}")
            continue
        mine = public_sig(code, name)
        if mine is None:
            out.append(f"no public {name} handler")
        elif mine != fwd[name]:
            out.append(f"{name}({mine}) differs from the include's ({fwd[name]})")

    for name in ("ktp_match_aborted", "ktp_match_end"):
        out += live_half_gate(src, name)
    out += live_half_flag(src)

    ab = body_of(src, "ktp_match_aborted")
    if ab:
        if re.search(r"\breason\b", ab[ab.index("{"):]):
            out.append("ktp_match_aborted branches on reason; it must close for every reason")
        if 'fn_netsnap_boundary("aborted")' not in ab:
            out.append("ktp_match_aborted writes no boundary line")
        for clear in ("gs_netMatchId[0] = 0", "gi_netHalf = 0"):
            if clear not in ab:
                out.append(f"ktp_match_aborted does not clear ({clear})")

    start = body_of(src, "ktp_match_start")
    if "fn_requery_takesshots()" not in start:
        out.append("ktp_match_start does not re-query hud_takesshots")
    rq = body_of(src, "fn_requery_takesshots")
    if not re.search(r'query_client_cvar\(id,\s*gs_cvars\[HUD_TAKESSHOTS_INDEX\],\s*"fn_querycvar"\)', rq):
        out.append("fn_requery_takesshots does not query hud_takesshots through fn_querycvar")
    for need in ("fn_note_query_sent(id)", "fn_note_tier_query(id, tier)", "!gb_FirstCheckComplete[id]"):
        if need not in rq:
            out.append(f"fn_requery_takesshots lacks {need}")

    prelive = start.find('server_cmd("ktp_net_flush %s prelive", matchId)')
    relabel = start.find('server_cmd("ktp_net_label %s %d", matchId, half)')
    if relabel < 0:
        out.append("ktp_match_start does not relabel to the live half")
    elif prelive < 0 or relabel < prelive:
        out.append("ktp_match_start relabels before the prelive flush")

    he = body_of(src, "ktp_half_end")
    if not label_cleared_after(he, "ktp_net_flush"):
        out.append("ktp_half_end leaves the engine label on the closed half")
    reset = he.find("gi_netHalf = 0")
    if reset < 0:
        out.append("ktp_half_end leaves the half set through halftime")
    elif reset < he.find('fn_netsnap_boundary("half_end")') or reset < he.find("ktp_net_flush"):
        out.append("ktp_half_end clears the half before its flush or boundary lines")
    if "gs_netMatchId[0] = 0" in he:
        out.append("ktp_half_end clears the match id")

    ns = body_of(src, "fn_netsnap_note")
    m = re.search(r"copy\(\s*(\w+)\s*,\s*charsmax\(\s*\1\s*\)\s*,\s*s_VALUE\s*\)", ns)
    if not m:
        out.append("fn_netsnap_note does not truncate the answer before comparing")
    else:
        v = m.group(1)
        cmp_ = re.search(r"equal\(\s*gs_netSnap\[id\]\[k\]\s*,\s*" + v + r"\s*\)", ns)
        if not cmp_ or cmp_.start() < m.start():
            out.append("fn_netsnap_note does not compare the truncated copy")
    if re.search(r"equal\(\s*gs_netSnap\[id\]\[k\]\s*,\s*s_VALUE\s*\)", ns):
        out.append("fn_netsnap_note compares the full answer with the stored copy")

    if "gs_enforcing_cvar" in code:
        out.append("gs_enforcing_cvar is back")
    return out


def in_fn(src: str, fn: str, old: str, new: str) -> str:
    """Replace the first `old` inside function `fn` only; unchanged if either is absent."""
    m = re.search(r"^(?:stock|public)[^\n(]*\b" + re.escape(fn) + r"\s*\(", src, re.M)
    if not m:
        return src
    k = src.find(old, m.end())
    nxt = re.search(r"^(?:stock|public)\s", src[m.end():], re.M)
    if k < 0 or (nxt and k >= m.end() + nxt.start()):
        return src
    return src[:k] + new + src[k + len(old):]


MUTATIONS = [
    ("include dropped", lambda s, i: (s.replace("#include <ktp_matchhandler>", ""), i)),
    ("handler tag drifts",
     lambda s, i: (s.replace("public ktp_match_end(const matchId[], const map[], MatchType:matchType,",
                             "public ktp_match_end(const matchId[], const map[], matchType,"), i)),
    ("forward gains a parameter",
     lambda s, i: (s, i.replace("forward ktp_half_end(const matchId[], const map[], MatchType:matchType, half,",
                                "forward ktp_half_end(const matchId[], const map[], MatchType:matchType, half, extra,"))),
    ("aborted handler removed",
     lambda s, i: (s.replace("public ktp_match_aborted(", "stock ktp_match_aborted_gone("), i)),
    ("aborted leaves the task running",
     lambda s, i: (re.sub(r"(public ktp_match_aborted\(.*?)\n\s*remove_task\(TASK_NETFLUSH_MINUTE\)", r"\1", s,
                          count=1, flags=re.S), i)),
    ("aborted flushes unconditionally",
     lambda s, i: (in_fn(s, "ktp_match_aborted", "if (gb_netHalfLive) {", "if (true) {"), i)),
    ("aborted keeps the match id",
     lambda s, i: (re.sub(r"(public ktp_match_aborted\(.*?)\n\s*gs_netMatchId\[0\] = 0", r"\1", s,
                          count=1, flags=re.S), i)),
    ("aborted filters on reason",
     lambda s, i: (in_fn(s, "ktp_match_aborted", "if (gb_netHalfLive) {",
                         "if (equal(reason, \"forcereset\") && gb_netHalfLive) {"), i)),
    ("match end flushes unconditionally",
     lambda s, i: (in_fn(s, "ktp_match_end", "if (gb_netHalfLive) {", "if (true) {"), i)),
    ("match end gates on the task again",
     lambda s, i: (in_fn(s, "ktp_match_end", "if (gb_netHalfLive) {",
                         "if (task_exists(TASK_NETFLUSH_MINUTE)) {"), i)),
    ("match end flushes outside the gate",
     lambda s, i: (in_fn(s, "ktp_match_end", "\tif (gb_netHalfLive) {",
                         "\tserver_cmd(\"ktp_net_flush %s %d\", matchId, gi_netHalf)\n\tif (gb_netHalfLive) {"), i)),
    ("match end leaves the flag set",
     lambda s, i: (in_fn(s, "ktp_match_end", "\t\tgb_netHalfLive = false\n", ""), i)),
    ("go-live does not set the flag",
     lambda s, i: (in_fn(s, "ktp_match_start", "\tgb_netHalfLive = true\n", ""), i)),
    ("flag survives a map change",
     lambda s, i: (in_fn(s, "plugin_init", "\tgb_netHalfLive = false\n", ""), i)),
    ("half end leaves the flag set",
     lambda s, i: (in_fn(s, "ktp_half_end", "\tgb_netHalfLive = false\n", ""), i)),
    ("flag set outside go-live",
     lambda s, i: (in_fn(s, "fn_netflush_minute", "{\n", "{\n\tgb_netHalfLive = true\n"), i)),
    ("go-live re-query removed", lambda s, i: (s.replace("\tfn_requery_takesshots()\n", ""), i)),
    ("re-query skips liveness accounting",
     lambda s, i: (re.sub(r"(stock fn_requery_takesshots\(\).*?)\n\s*fn_note_query_sent\(id\)", r"\1", s,
                          count=1, flags=re.S), i)),
    ("half kept through halftime",
     lambda s, i: (re.sub(r"(public ktp_half_end\(.*?)\n\s*gi_netHalf = 0", r"\1", s, count=1, flags=re.S), i)),
    ("half cleared before the boundary lines",
     lambda s, i: (s.replace('\tfn_netsnap_boundary("half_end")\n'
                             '\t// Halftime is not half 1; snapshot lines until the next start carry half=0.\n'
                             '\tgi_netHalf = 0',
                             '\tgi_netHalf = 0\n\tfn_netsnap_boundary("half_end")'), i)),
    ("snapshot compares the full answer",
     lambda s, i: (s.replace("equal(gs_netSnap[id][k], v)", "equal(gs_netSnap[id][k], s_VALUE)"), i)),
    ("go-live keeps the prelive label",
     lambda s, i: (in_fn(s, "ktp_match_start", '\tserver_cmd("ktp_net_label %s %d", matchId, half)\n', ""), i)),
    ("go-live relabels before the prelive flush",
     lambda s, i: (in_fn(s, "ktp_match_start", '\tserver_cmd("ktp_net_flush %s prelive", matchId)\n', "")
                   .replace('\tserver_cmd("ktp_net_label %s %d", matchId, half)\n',
                            '\tserver_cmd("ktp_net_label %s %d", matchId, half)\n'
                            '\tserver_cmd("ktp_net_flush %s prelive", matchId)\n', 1), i)),
    ("half end leaves the label on",
     lambda s, i: (in_fn(s, "ktp_half_end", '\tserver_cmd("ktp_net_label - -")\n', ""), i)),
    ("match end leaves the label on",
     lambda s, i: (in_fn(s, "ktp_match_end", '\t\tserver_cmd("ktp_net_label - -")\n', ""), i)),
    ("aborted leaves the label on",
     lambda s, i: (in_fn(s, "ktp_match_aborted", '\t\tserver_cmd("ktp_net_label - -")\n', ""), i)),
    ("dead guard restored",
     lambda s, i: (s.replace("new bool:gb_queryJustHandled", "new gs_enforcing_cvar[33][32]\nnew bool:gb_queryJustHandled"), i)),
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sma", default="ktp_cvar.sma")
    ap.add_argument("--inc", default=os.path.join("include", "ktp_matchhandler.inc"))
    args = ap.parse_args()
    src = open(args.sma, encoding="utf-8", errors="replace").read()
    inc = open(args.inc, encoding="utf-8", errors="replace").read()

    if not forward_sigs(inc) or not body_of(src, "ktp_match_end"):
        print("FAIL: could not parse the include or find ktp_match_end -- the check is blind")
        return 2

    failed = problems(src, inc)
    for p in failed:
        print(f"FAIL: {p}")

    for label, mutate in MUTATIONS:
        ms, mi = mutate(src, inc)
        if (ms, mi) == (src, inc):
            print(f"FAIL: CONTROL {label}: mutation did not apply")
            failed.append(label)
        elif not problems(ms, mi):
            print(f"FAIL: CONTROL {label}: mutation passed the check")
            failed.append(label)

    if failed:
        return 1
    print(f"OK -- match-forward invariants hold; {len(MUTATIONS)} mutation controls fail as expected.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
