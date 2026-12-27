#!/usr/bin/env python3
"""Every `%L` call must pass what its dictionary line takes.

AMXX fills a dictionary line's placeholders from the arguments after the key, and
nothing checks the two against each other: an extra or misplaced argument prints as
garbage instead of failing. data/lang/ktp_cvar.txt must stay the fleet's file byte
for byte, so a mismatch is fixed in the call.

    python3 tools/check_lang_calls.py [--sma ktp_cvar.sma] [--lang data/lang/ktp_cvar.txt]

Exits 0 when every call matches, 1 otherwise, 2 when no call was found.
"""
from __future__ import annotations

import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_interp_pairing import strip_comments  # noqa: E402

CALL = re.compile(r'"%L"\s*,\s*LANG_SERVER\s*,\s*"(\w+)"((?:\s*,\s*[\w\[\]]+)*)\s*\)')


def problems(src: str, lang: str) -> tuple[int, list[str]]:
    code = strip_comments(src)
    lines = dict(re.findall(r"^(\w+)\s*=\s*(.*)$", lang, re.M))
    calls = CALL.findall(code)
    out = []
    if len(calls) != code.count('"%L"'):
        out.append(f"read {len(calls)} of {code.count(chr(34) + '%L' + chr(34))} %L calls")
    for key, rest in calls:
        if key not in lines:
            out.append(f"{key} is not in the dictionary")
            continue
        specs = re.findall(r"%[-\d.]*([a-zA-Z])", lines[key])
        args = [a.strip() for a in rest.split(",")[1:]]
        if len(specs) != len(args):
            out.append(f"{key} takes {len(specs)} values, the call passes {len(args)}: {', '.join(args)}")
    return len(calls), out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sma", default="ktp_cvar.sma")
    ap.add_argument("--lang", default="data/lang/ktp_cvar.txt")
    args = ap.parse_args()
    src = open(args.sma, encoding="utf-8", errors="replace").read()
    lang = open(args.lang, encoding="utf-8", errors="replace").read()

    found, failed = problems(src, lang)
    if not found:
        print("FAIL: no %L call found -- the check is blind")
        return 2
    mutated = src.replace("PLUGIN_VERSION, PLUGIN_AUTHOR)\n\tserver_print", "PLUGIN_VERSION, 2026, PLUGIN_AUTHOR)\n\tserver_print", 1)
    if mutated == src or not problems(mutated, lang)[1]:
        failed.append("CONTROL: an extra argument on the startup line was not caught")
    for p in failed:
        print(f"FAIL: {p}")
    if failed:
        return 1
    print(f"OK -- {found} %L calls match their dictionary lines.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
