#!/usr/bin/env python3
"""Regression gate for the v7.48 client-value syntax check.

THE DEFECT. Both response paths turned the client's raw string into a float with
core floatstr() and judged the float. floatstr (KTPAMXX amxmodx/float.cpp) copies
into a 60-byte buffer and returns 0.0 for a string of 60 or more characters, and
otherwise is glibc atof, which also reads "nan", "inf", hex and exponent forms.
So `gl_picmip 2.000...` padded past 59 characters read as 0.0 and passed every
"must be 0" rule, and `nan` passed every exact-value rule (NaN makes the
`floatabs(v - cal) <= eps` compare true).

THE FIX. fn_client_value() accepts only a plain decimal ([-]digits[.digits] or
[-].digits) of at most CLIENT_VALUE_MAX_LEN characters, plus the client's literal
"Bad CVAR request" answer for a cvar it does not register (kept at 0.0 so an
absent cvar is not corrected every poll). Anything else is a violation.

  Part 1 reads the SHIPPED SOURCE: neither response path calls floatstr on the
  client string, both run fn_client_value before judging and reject through
  fn_reject_client_value, the length cap sits between the longest table string
  and floatstr's limit, and the helper body is the one Part 2 models.

  Part 2 runs a Python model of that body over the accepted and rejected forms,
  and over every table string (a correction the helper would reject would loop).

  Part 3 runs the conditions of fn_checkvalues, taken from the source, over every
  exact rule. Each way a client writes the required value back (the table string,
  the engine's own "%f" and "%d", padded and shortened decimals) must pass, and the
  nearest value that is not the required one must be corrected.

  A refused answer must reach the log as printable text. Chat, the blocked notice and
  the embed must show the text of a refused answer and of any exact-rule answer, within
  what a client shows of one line, and a cut embed list must say how many are missing.

Mutations at the bottom each break one property and must fail the check.

    python3 tools/check_client_value.py [--sma ktp_cvar.sma]

Exits 0 when every check passes, 1 otherwise, 2 when the parser is blind.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_interp_pairing import body_of, strip_comments, table  # noqa: E402

FLOATSTR_LIMIT = 60  # float.cpp: nLen >= sizeof szSource (60) returns 0
ABSENT_REPLY = "Bad CVAR request"

# sha256 of the whitespace-normalized, comment-stripped fn_client_value body the
# model below transcribes. A change to the helper must change the model with it.
HELPER_PIN = "ff95e9ac72a844c4e74c0fd7471c15d3769dcf6040f68762e90baddb14ad28c1"


def norm(body: str) -> str:
    return re.sub(r"\s+", "", body)


def model(s: str, max_len: int) -> bool:
    """Transcription of fn_client_value: True when the value is judged."""
    if s == ABSENT_REPLY:
        return True
    i, digits, dot = 0, 0, False
    if s[:1] == "-":
        i += 1
    while i < len(s):
        if i >= max_len:
            return False
        c = s[i]
        if "0" <= c <= "9":
            digits += 1
        elif c == "." and not dot:
            dot = True
        else:
            return False
        i += 1
    return digits > 0


def f32(s: str) -> float:
    """AMXX floatstr() on a value fn_client_value accepts."""
    return struct.unpack("f", struct.pack("f", float(s)))[0]


def step(v: float, up: bool) -> float:
    """The float32 next to v."""
    bits = struct.unpack("i", struct.pack("f", v))[0] + (1 if up == (v >= 0) else -1)
    return struct.unpack("f", struct.pack("i", bits))[0]


def written_back(required: str) -> list[str]:
    """Every way a client writes the required value: typed or corrected (verbatim),
    Cvar_SetValue ("%d" for a whole number, else "%f"), and equal decimals."""
    v = f32(required)
    forms = [required, "%f" % v, "%g" % v]
    forms.append(required + ("000" if "." in required else ".0"))
    if v == int(v):
        forms += ["%d" % v, required + "."]
    if required.lstrip("-").startswith("0."):
        forms.append(required.replace("0.", ".", 1))
    if v == 0:
        forms += ["-0", "-0.0", "00", "0.000000"]
    return forms


def not_required(required: str, max_len: int) -> list[str]:
    """The nearest plain decimals that are a different float."""
    v = f32(required)
    if v == 0:
        tiny = "0." + "0" * (max_len - 3) + "1"
        return [tiny, "-" + tiny.replace("00", "0", 1), "1", "-1"]
    return ["%.12f" % step(v, True), "%.12f" % step(v, False), "0", "%f" % (v * 2)]


def exact_verdict(cond: str, answer: str, required: str, eps: float) -> bool:
    """fn_checkvalues' own condition, translated and run. True when it corrects."""
    expr = re.sub(r"!(?!=)", " not ", cond).replace("&&", " and ").replace("||", " or ")
    return bool(eval(" ".join(expr.split()), {"__builtins__": {}}, {  # noqa: S307
        "valueFromPlayer": f32(answer), "calFloatValue": f32(required),
        "s_VALUE": answer, "s_CALVALUE": required, "inverse_p": "-" + required,
        "equal": lambda a, b: a == b, "floatabs": abs, "FLOAT_PRECISION": eps}))


def exact_problems(code: str, max_len: int) -> list[str]:
    body = body_of(code, "fn_checkvalues")
    conds = re.findall(r"if\s*\((!.*?)\)\s*\{\s*isInvalid = true", body, re.S)
    if len(conds) != 2 or "M_PITCH_INDEX" not in body[:body.find(conds[0])]:
        return ["fn_checkvalues: expected the m_pitch condition, then the general one"]
    m = re.search(r"FLOAT_PRECISION\s*=\s*([0-9.]+)", code)
    eps = float(m.group(1)) if m else 0.0
    start = int(re.search(r"#define\s+MIN_MAX_CVAR_START\s+(\d+)", code).group(1))
    pitch = int(re.search(r"#define\s+M_PITCH_INDEX\s+(\d+)", code).group(1))
    out = []
    names, cal = table(code, "gs_cvars"), table(code, "gs_calvalues")
    for i in range(start):
        req, cond = cal[i], conds[0] if i == pitch else conds[1]
        good, bad = written_back(req), not_required(req, max_len)
        if i == pitch:
            good += written_back("-" + req)
            bad += not_required("-" + req, max_len)
        for v in good:
            if not model(v, max_len) or exact_verdict(cond, v, req, eps):
                out.append(f"{names[i]}: the client's {v!r} is corrected although it is {req}")
        for v in bad:
            if not model(v, max_len):
                out.append(f"CONTROL {names[i]}: {v!r} never reaches the compare")
            elif not exact_verdict(cond, v, req, eps):
                out.append(f"{names[i]}: {v!r} passes as {req}")
    return out


CLIENT_LINE = 126  # bytes a client shows of one message, less the newline client_print adds


def define(code: str, name: str) -> int:
    m = re.search(r"^#define\s+" + name + r"\s+(\d+)", code, re.M)
    return int(m.group(1)) if m else 0


def display_problems(code: str) -> list[str]:
    """Chat, the blocked notice and the embed show the answer's text, whole and in room."""
    out = []
    enforce = body_of(code, "fn_enforce_cvar")
    raw_len, chat_len = define(code, "RAW_ANSWER_LEN") - 1, define(code, "CHAT_ANSWER_LEN") - 1
    title = re.search(r'#define\s+PLUGIN_NAME\s+"([^"]*)"', code).group(1)
    names, cal, alt = (table(code, t) for t in ("gs_cvars", "gs_calvalues", "gs_altvalues"))
    start = define(code, "MIN_MAX_CVAR_START")
    # Longest cvar name together with the longest value it can be corrected to.
    pair = max(len(n) + max(len(cal[i]) + (n == "m_pitch"), len(alt[i - start]) if i >= start else 0)
               for i, n in enumerate(names))

    public = re.search(r'fn_printable_answer\(raw, shown, charsmax\(shown\)\)\s*client_print\(0, print_chat, '
                       r'"([^"]*)", PLUGIN_NAME, gs_logname, s_CVARNAME, shown, required\)', enforce)
    blocked = re.search(r'"([^"]*violation of[^"]*)", s_CVARNAME, current, required\)', enforce)
    if not public:
        out.append("the public line does not show the answer's text")
    elif len(public.group(1).replace("%s", "")) + len(title) + 31 + pair + chat_len > CLIENT_LINE:
        out.append("the public line can run past what a client shows")
    if not blocked:
        out.append("the blocked notice does not show the answer's text")
    elif len(blocked.group(1).replace("%s", "")) + pair + raw_len > CLIENT_LINE:
        out.append("the blocked notice can run past what a client shows")
    if not re.search(r'Your value: +%s", current\)', enforce):
        out.append("the console notice does not show the answer's text")
    if not re.search(r"if \(raw\[0\] != EOS\)\s*copy\(current, charsmax\(current\), raw\)", enforce):
        out.append("the blocked notice's value is not taken from the answer's text")

    m = re.search(r"^flush_discord_violations\(id\) \{(.*?)^\}", code, re.M | re.S)
    embed = m.group(1) if m else ""
    row = re.search(r'"([^"]*)",\s*g_discordCvarNames\[id\]\[i\], times, shown, g_discordCvarCorrected', embed)
    if not row or not re.search(r'"`%s`", g_discordCvarRaw\[id\]\[i\]\)', embed):
        out.append("the embed does not show the answer's text")
        return out
    more = re.search(r"if \(i < g_discordViolationCount\[id\]\)\s*formatex\([^;]*?"
                     r'"(and %d more)", g_discordViolationCount\[id\] - i\)', embed)
    if not more:
        out.append("a cut embed list does not say how many are missing")
    widest = len(row.group(1).replace("%s", "").replace("^n", "\n").encode()) + pair + 11 + raw_len + 2
    if "charsmax(description) - EMBED_ROW_ROOM" not in embed \
            or define(code, "EMBED_ROW_ROOM") < widest + len("and 32 more"):
        out.append("the embed list can end without room for a row and the count")
    return out


def raw_answer_problems(code: str) -> list[str]:
    out = []
    for fn, arg in (("client_cvar_changed", "value"), ("fn_querycvar", "s_VALUE")):
        if not re.search(r"fn_reject_client_value\([^)]*,\s*" + arg + r"\s*\)", body_of(code, fn)):
            out.append(f"{fn}() does not hand the refused answer on")
    rej = body_of(code, "fn_reject_client_value")
    if not re.search(r"fn_printable_answer\(s_VALUE, raw,", rej) or not re.search(r"defer_enforcement\(.*, raw\)", rej):
        out.append("fn_reject_client_value does not defer the printable answer")
    if not re.search(r"log_amx\([^;]*?raw=\^\"%s\^\"\",[^;]*?,\s*raw\)", body_of(code, "fn_enforce_cvar")):
        out.append("fn_enforce_cvar does not log the refused answer")
    if not re.search(r"defer_enforcement\([^)]*, raw\)", body_of(code, "fn_checkvalues")):
        out.append("fn_checkvalues does not hand the answer on as text")
    if not re.search(r"!fn_client_value\(raw, readable\)[^{]*\{\s*log_amx\([^;]*CVAR_ANSWER_REJECTED",
                     body_of(code, "fn_enforce_cvar")):
        out.append("CVAR_ANSWER_REJECTED is not limited to refused answers")
    out += display_problems(code)
    printable = body_of(code, "fn_printable_answer")
    for need in ("< ' '", "> '~'", "== 34", "== 37", "== 92", "== 96"):
        if need not in printable:
            out.append(f"fn_printable_answer no longer replaces characters {need}")
    m = re.search(r"^#define\s+RAW_ANSWER_LEN\s+(\d+)", code, re.M)
    if not m or int(m.group(1)) - 1 <= (max_len_of(code) or 0):
        out.append("RAW_ANSWER_LEN does not leave room to show that an answer was too long")
    return out


def max_len_of(src: str) -> int | None:
    m = re.search(r"^#define\s+CLIENT_VALUE_MAX_LEN\s+(\d+)", src, re.M)
    return int(m.group(1)) if m else None


def problems(src: str) -> list[str]:
    out: list[str] = []
    code = strip_comments(src)

    for fn, arg in (("client_cvar_changed", "value"), ("fn_querycvar", "s_VALUE")):
        b = body_of(code, fn)
        if not b:
            out.append(f"{fn}() not found")
            continue
        if re.search(r"floatstr\s*\(\s*" + arg + r"\s*\)", b):
            out.append(f"{fn}() converts the client string with floatstr directly")
        call = re.search(r"fn_client_value\s*\(\s*" + arg + r"\s*,", b)
        if not call:
            out.append(f"{fn}() does not run fn_client_value on {arg}")
            continue
        rej = re.search(r"fn_reject_client_value\s*\(", b)
        if not rej or rej.start() < call.start():
            out.append(f"{fn}() does not reject through fn_reject_client_value after the check")
        judge = re.search(r"fn_check(values|altallowed)\s*\(", b)
        if judge and judge.start() < call.start():
            out.append(f"{fn}() judges the value before checking its syntax")

    rej_body = body_of(code, "fn_reject_client_value")
    if not re.search(r"defer_enforcement\s*\(\s*id\s*,\s*cvar_index\s*,", rej_body or ""):
        out.append("fn_reject_client_value does not defer an enforcement")

    max_len = max_len_of(code)
    if max_len is None:
        out.append("CLIENT_VALUE_MAX_LEN not defined")
        return out
    if max_len >= FLOATSTR_LIMIT:
        out.append(f"CLIENT_VALUE_MAX_LEN {max_len} reaches floatstr's {FLOATSTR_LIMIT}-character 0.0 return")

    m = re.search(r'CVAR_ABSENT_REPLY\[\]\s*=\s*"([^"]*)"', code)
    if not m or m.group(1) != ABSENT_REPLY:
        out.append(f'CVAR_ABSENT_REPLY is not "{ABSENT_REPLY}"')

    helper = body_of(code, "fn_client_value")
    if not helper:
        out.append("fn_client_value() not found")
    elif hashlib.sha256(norm(helper).encode()).hexdigest() != HELPER_PIN:
        out.append("fn_client_value() changed; update model() in this file, then HELPER_PIN "
                   f"to {hashlib.sha256(norm(helper).encode()).hexdigest()}")

    # Part 2: the model, at the shipped cap.
    accept = ["0", "1", "-0.022", "0.01", ".5", "-.5", "1.", "100000", "0.0166666667",
              ABSENT_REPLY, "2." + "0" * (max_len - 2)]
    reject = ["", "-", ".", "nan", "NaN", "inf", "-inf", "0x1", "1e5", "1E-2", "+1", " 1",
              "1 ", "1.2.3", "--1", "0,5", "2." + "0" * (max_len - 1),
              "2." + "0" * 60]
    for v in accept:
        if not model(v, max_len):
            out.append(f"model rejects a plain value {v!r}")
    for v in reject:
        if model(v, max_len):
            out.append(f"model accepts {v!r}")
    for name in ("gs_calvalues", "gs_altvalues"):
        for v in table(code, name):
            if not model(v, max_len):
                out.append(f"{name} entry {v!r} would be rejected, so its own correction loops")
    ip = re.search(r'inverse_p\[\]\s*=\s*"([^"]*)"', code)
    if ip and not model(ip.group(1), max_len):
        out.append("inverse_p would be rejected")
    return out + exact_problems(code, max_len) + raw_answer_problems(code)


MUTATIONS = [
    ("exact rule with a tolerance",
     lambda s: s.replace("if (!(valueFromPlayer == calFloatValue || equal(s_VALUE, s_CALVALUE)))",
                         "if (!(floatabs(valueFromPlayer - calFloatValue) <= 0.00005 || equal(s_VALUE, s_CALVALUE)))", 1)),
    ("exact rule on the string alone",
     lambda s: s.replace("if (!(valueFromPlayer == calFloatValue || equal(s_VALUE, s_CALVALUE)))",
                         "if (!(equal(s_VALUE, s_CALVALUE)))", 1)),
    ("m_pitch accepted at one sign only",
     lambda s: s.replace("valueFromPlayer == -calFloatValue ||", "", 1)),
    ("refused answer dropped before the log",
     lambda s: s.replace("cvar_index >= MIN_MAX_CVAR_START, raw)", "cvar_index >= MIN_MAX_CVAR_START)", 1)),
    ("refused answer logged with its quotes",
     lambda s: s.replace("s[i] == 34 || ", "", 1)),
    ("percent sign reaches chat",
     lambda s: s.replace("s[i] == 37 || ", "", 1)),
    ("exact correction without its text",
     lambda s: s.replace("defer_enforcement(id, cvar_index, valueFromPlayer, false, raw)",
                         "defer_enforcement(id, cvar_index, valueFromPlayer, false)", 1)),
    ("readable answer logged as refused",
     lambda s: s.replace(" && !fn_client_value(raw, readable)", "", 1)),
    ("public line back to a rounded number",
     lambda s: s.replace("(%s) - corrected to %s\", PLUGIN_NAME, gs_logname, s_CVARNAME, shown,",
                         "(%.3f) - corrected to %s\", PLUGIN_NAME, gs_logname, s_CVARNAME, valueFromPlayer,", 1)),
    ("public line too long for a client",
     lambda s: s.replace("#define CHAT_ANSWER_LEN 24", "#define CHAT_ANSWER_LEN 40", 1)),
    ("blocked notice back to a number",
     lambda s: s.replace("(current: %s, required: %s)\", s_CVARNAME, current,",
                         "(current: %.6f, required: %s)\", s_CVARNAME, valueFromPlayer,", 1)),
    ("console notice back to a number",
     lambda s: s.replace("Your value:    %s\", current)", "Your value:    %.6f\", valueFromPlayer)", 1)),
    ("blocked notice ignores the text",
     lambda s: s.replace("copy(current, charsmax(current), raw)", "copy(current, charsmax(current), required)", 1)),
    ("embed drops the text",
     lambda s: s.replace("\"`%s`\", g_discordCvarRaw[id][i])", "\"%.3f\", g_discordCvarValues[id][i])", 1)),
    ("cut embed list says nothing",
     lambda s: s.replace("\"and %d more\"", "\"\"", 1)),
    ("no room kept for the count",
     lambda s: s.replace("#define EMBED_ROW_ROOM 128", "#define EMBED_ROW_ROOM 90", 1)),
    ("query path back to raw floatstr",
     lambda s: s.replace("new Float:valueFromPlayer\n\tif (!fn_client_value(s_VALUE, valueFromPlayer)) {",
                         "new Float:valueFromPlayer = floatstr(s_VALUE)\n\tif (false) {", 1)),
    ("forward path skips the check",
     lambda s: s.replace("if (!fn_client_value(value, valueFromPlayer))",
                         "valueFromPlayer = floatstr(value)\n\t\tif (false)", 1)),
    ("cap at floatstr's limit",
     lambda s: re.sub(r"(#define\s+CLIENT_VALUE_MAX_LEN\s+)\d+", r"\g<1>60", s, count=1)),
    ("cap below a table string",
     lambda s: re.sub(r"(#define\s+CLIENT_VALUE_MAX_LEN\s+)\d+", r"\g<1>4", s, count=1)),
    ("helper edited without the model",
     lambda s: s.replace("else if (s[i] == '.' && !dot)", "else if ((s[i] == '.' || s[i] == 'e') && !dot)", 1)),
    ("absent reply renamed",
     lambda s: s.replace('CVAR_ABSENT_REPLY[] = "Bad CVAR request"', 'CVAR_ABSENT_REPLY[] = "Bad cvar request"', 1)),
    ("reject no longer enforces",
     lambda s: s.replace("defer_enforcement(id, cvar_index, 0.0,", "fn_reset_enforce_tracking(id, cvar_index) //", 1)),
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sma", default="ktp_cvar.sma")
    args = ap.parse_args()
    src = open(args.sma, encoding="utf-8", errors="replace").read().replace("\r\n", "\n")

    if not body_of(src, "fn_checkvalues") or not table(src, "gs_calvalues"):
        print("FAIL: could not find fn_checkvalues or gs_calvalues -- the check is blind")
        return 2

    failed = problems(src)
    for p in failed:
        print(f"FAIL: {p}")

    for label, mutate in MUTATIONS:
        ms = mutate(src)
        if ms == src:
            print(f"FAIL: CONTROL {label}: mutation did not apply")
            failed.append(label)
        elif not problems(ms):
            print(f"FAIL: CONTROL {label}: mutation passed the check")
            failed.append(label)

    if failed:
        return 1
    print(f"OK -- client values are syntax-checked before judging; {len(MUTATIONS)} mutation controls fail as expected.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
