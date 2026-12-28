"""A player name is escaped in every Discord embed, run on ktp_cvar.sma's own source."""
from __future__ import annotations

import os
import re
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from _pawn_sim import Sim  # noqa: E402

NAME = "[rules](http://x.test)*b*_`|>#~"
ESCAPED = "\\[rules\\]\\(http://x.test\\)\\*b\\*\\_\\`\\|\\>\\#\\~"
EM = "**Player:** "


@pytest.fixture
def sim():
    s = Sim()
    s.player(1, name=NAME)
    s.g["gp_cvar_discord"] = s.native("register_cvar", ["ktp_cvar_discord", "1"], None)
    return s


def violate(sim):
    # fn_enforce_cvar has just read these when it buffers a violation.
    sim.g.update(gs_logname=NAME, gs_logauthid="STEAM_0:0:42", gs_logip="198.51.100.1")
    sim.call("buffer_discord_violation", [1, "gl_picmip", 2.0, "2", "0"])
    sim.call("flush_discord_violations", [1])


@pytest.mark.parametrize("act, title", [
    (violate, "CVAR Violations"),
    (lambda s: s.call("fn_alert_query_silence", [1]), "CVAR Query Silence"),
    (lambda s: s.call("fn_alert_tier_silence", [1, 0]), "CVAR Tier Silence"),
])
def test_the_name_is_escaped_in_the_embed(sim, act, title):
    act(sim)
    assert [t.split("> ")[1] for t, _ in sim.embeds] == [title]
    assert f"{EM}{ESCAPED}\n" in sim.embeds[0][1] and NAME not in sim.embeds[0][1]


def test_the_log_keeps_the_name_as_typed(sim):
    sim.call("fn_alert_query_silence", [1])
    assert any(NAME in line for line in sim.logs)


@pytest.mark.parametrize("tier", [0, 1])
def test_the_longest_name_does_not_cut_the_silence_embed(sim, tier):
    sim.player(1, name="*" * 31, auth="STEAM_0:1:" + "9" * 24, ip="255.255.255.255")
    sim.g["gi_unansweredTier"][1][tier] = 99999
    sim.g["gf_tierSilenceStart"][1][tier] = -99999.0
    sim.call("fn_alert_tier_silence", [1, tier])
    assert EM + "\\*" * 31 + "\n" in sim.embeds[0][1]
    assert sim.embeds[0][1].endswith("Tripwire only, no action taken.")


@pytest.mark.parametrize("name, maxlen, expected", [
    ("Plain Name 123", 63, "Plain Name 123"),
    ("*" * 31, 63, "\\*" * 31),
    ("ab*", 3, "ab"),       # no room for the pair: a lone backslash would escape what follows
    ("ab*", 4, "ab\\*"),
])
def test_escape_fits_the_buffer(sim, name, maxlen, expected):
    got = {}
    sim.call("escape_markdown", [name, "", maxlen], [None, lambda v: got.update(v=v), None])
    assert got["v"] == expected


def test_joining_prints_nothing_to_the_player(sim):
    """No chat line may carry the plugin's version to a client."""
    prints = re.findall(r"client_print\((?!0,)[^\n]*", sim.src.code)
    assert not [p for p in prints if "PLUGIN_VERSION" in p]
    assert re.search(r"\bPLUGIN_VERSION\b", sim.src.code)   # control: the name still exists
