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

Mutations at the bottom each break one property and must fail the check.

    python3 tools/check_client_value.py [--sma ktp_cvar.sma]

Exits 0 when every check passes, 1 otherwise, 2 when the parser is blind.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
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
    return out


MUTATIONS = [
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
