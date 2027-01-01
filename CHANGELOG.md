# Changelog

All notable changes to KTP Cvar Checker will be documented in this file.

## Unreleased

- **The Source Invariants include check now compares declarations, not comments.** It failed every open
  branch whenever KTPMatchHandler reworded a comment in `ktp_matchhandler.inc`. A changed or added forward
  still fails; a comment-only difference is a notice on the run. `tools/check_matchhandler_header.py` is the
  comparer KTPHLTVRecorder, KTPPracticeMode and KTPScoreTracker already use, with its self-test.
- **`compile.sh` builds in a private temp dir** (`mktemp -d`, removed on exit) instead of the fixed
  `/tmp/ktpbuild`, so two builds at once no longer take each other's files.
  `tools/test_compile_tempdir.py` runs two together in Source Invariants.
- README names the licence the `LICENSE` file holds, GPL v3. The old second "Unreleased" heading below
  is now under 7.32, the version it shipped in.
- **`compile.sh` now refuses to build when the sibling KTPMatchHandler checkout's `ktp_matchhandler.inc` differs from the vendored copy** (it used to warn and build with the sibling's). A sibling on a stale branch could build the fleet artifact against old forward signatures while CI stayed green on the vendored copy. `KTP_ALLOW_MH_INC_DRIFT=1` builds anyway. A new Source Invariants job fetches the include from KTPMatchHandler `main` and fails when the vendored copy differs, so a refresh is owed the moment the upstream copy moves.
- Refreshed the vendored include again from KTPMatchHandler `main` (`fc50279`): comment-only, it names the new `abandoned_regulation` abort reason. Signatures are unchanged, so the built plugin is unaffected.
- Refreshed the vendored include from KTPMatchHandler #96: comment-only, it names the `score_unverified` and four relocation abort reasons. Signatures are unchanged, so the built plugin is unaffected.
- Refreshed the vendored `include/ktp_matchhandler.inc` from KTPMatchHandler `main`. Comment-only (the `abandoned_ot` reason and the "2nd half abandoned" wording); forward signatures are unchanged, so the built plugin is unaffected.
- **`data/lang/ktp_cvar.txt` now matches the file the fleet runs, byte for byte (CRLF).** The repo copy
  was LF, lacked the MOTD keys, and still had the pre-7.38 layout, so pushing it through the
  distributor would have stripped keys fleet-wide. `FCOS_LANG_LOG_ENTRY` prints the KTP value with
  `%s`, matching the bound string 7.38 passes. Live md5 `9bde50a64dba40c92eaf58134cca6616`.

## 7.53

**Player names are markdown-escaped in Discord embeds.** Characters such as `*`, `` ` `` and `[` in a
name could change the layout of the embed or render as a link. The violation, query-silence and
tier-silence embeds now escape them, as KTPFileChecker does. Chat and the log keep the name as typed.

**Joining players no longer get a chat line with the plugin's name and version.** It was sent 5 s after
each join and told every client which version was running. `amx_ktp_versions`, the `ktp_cvar_version`
cvar and the startup log line still report it.

## 7.52

**Exact rules compare exactly.** An exact rule (`gl_picmip 0`, `m_side 0.8`) now accepts the required
value and nothing else; `m_pitch` still accepts either sign. A correction is the table's own string and
parses to the same float, and so does every other way a client writes the value back: the engine's
`0.022000` for `0.022`, trailing zeros, a missing leading zero. `tools/check_client_value.py` runs the
plugin's own condition over all of those for each exact rule.

**An answer that is not a plain decimal is logged as the client sent it.** The correction line can only
show it as `0.000000`, so the log also carries `event=CVAR_ANSWER_REJECTED ... cvar=<name>
raw="<answer>"` with each correction and once when the cvar goes blocked. The correction line itself is
unchanged.

**Chat, the blocked notice and the embed show the client's own text** for such an answer and for every
exact rule, where a rounded number could read the same as the required one. Range rules still show the
number. Control and non-ASCII characters, double quotes, percent signs, backslashes and backticks are
replaced with `?`, an empty answer reads `(empty)`, and one over 39 characters (23 in the public line, to
fit what a client shows) is cut with `...`.

**A long embed list says what it left out.** When the rows do not all fit, the last line is `and N more`.

**The startup line names the author again.** The call passed four values to a dictionary line that takes
three, so the author slot printed garbage. The dictionary file is unchanged: it must stay the fleet's copy
byte for byte. `tools/check_lang_calls.py` compares each `%L` call with its line.

The unused editor footer is gone, and the second defer bitmask now says why it is there.

## 7.51

**The engine's net-slice label follows the half, not the last flush.** The engine files a
disconnect's `net_client` slice under the label of the last `ktp_net_flush`. At go-live that was the
`prelive` flush, and the first numbered flush comes 10 s later, so a drop in the first 10 s of a
half was filed as `half=prelive`. After a half's closing flush the label stayed on that half for its
15 s freshness window, so players leaving right after the match got post-match slices filed under
the finished half. The plugin now sends `ktp_net_label <match> <half>` right after the `prelive`
flush and `ktp_net_label - -` after every closing flush (`ktp_half_end`, and the gated flushes in
`ktp_match_end` and `ktp_match_aborted`). Needs a KTP-ReHLDS engine with `ktp_net_label`; an older
engine ignores the unknown command silently (`sv_echo_unknown_cmd` is 0), so the plugin behaves as
7.50 there. `tools/check_match_forwards.py` holds the order.

## 7.50

**`ktp_match_end` flushes the net slice only while a half is live.** KTPMatchHandler also fires
`ktp_match_end` from the next map's `plugin_cfg`, for a regulation half abandoned by a level change
and for a second half found finished after the fact. The handler flushed unconditionally, so it
sent one slice labelled with the dead match and half that ran from the last 10 s tick on the old
map through the level change, and refreshed the engine label so a client dropping in the first
15 s of the new map was filed under that half. It now flushes only when a half is live, the way
`ktp_match_aborted` already did.

Both handlers gate on a `gb_netHalfLive` flag instead of `task_exists(TASK_NETFLUSH_MINUTE)`. It is
set in `ktp_match_start` and cleared in `ktp_half_end`, `ktp_match_end`, `ktp_match_aborted` and
`plugin_init` (which re-runs per map in extension mode), so each OT round's `ktp_match_start` sets
it again. `ktp_half_end` still flushes unconditionally. The match-end boundary snapshot and the
match id / half reset are unchanged. `tools/check_match_forwards.py` holds the gate.

## 7.49

**A long net cvar value no longer logs a snapshot "change" on every poll.** `fn_netsnap_note`
stored an 11-character copy of each net cvar's value but compared the stored copy with the full
answer, so a value of 12 or more characters (`rate 100000.00000` is in range) never matched and
wrote a `NETOBS_SNAPSHOT why=change` line every time the cvar was answered. `rate`,
`cl_updaterate`, `cl_cmdrate` and `ex_interp` are priority cvars, so one long value wrote about
15 lines a minute for that player, each one a `ktp_client_settings` row, and on a full server
enough to push other players' lines out of the aggregator's read window. The value is now
truncated first and the truncated copy is compared. (7.48's 32-character cap does not remove
this: 12 to 32 characters is still a valid value.)

**Snapshot lines written at halftime carry `half=0`.** `ktp_half_end` left the half at 1, so
after the halftime level change every player's reconnect `first` line, and any `change` during
ready-up, was labelled `half=1`, and a "latest half-1 settings" query returned what the player
set for half 2. The half is now cleared after the half-end flush and boundary lines (which still
say half 1) and set again by the next `ktp_match_start`; the match id is kept. The aggregator
already stores 0 as NULL.

The `ktp_match_aborted` comment now says it closes for any reason, which it does.

## 7.48

**A client value is syntax-checked before it is judged.** Both response paths converted the
client's raw string with core `floatstr()`, which returns 0.0 for a string of 60 or more
characters and otherwise is glibc `atof`. So `gl_picmip 2.000…` padded past 59 characters read
as 0.0 and passed every "must be 0" rule (`r_fullbright`, `gl_picmip`, `r_lightmap`, and
`cl_bob`, whose range starts at 0), with no correction and no log line; and `nan` matched every
exact value, because NaN makes the tolerance compare true. Hex and exponent forms could also
read differently on the server and the client. A value must now be a plain decimal
(`[-]digits[.digits]` or `[-].digits`) of at most 32 characters, which every table string is and
which stays under `floatstr`'s limit. Anything else is a violation: an exact cvar is corrected
to its value, a range cvar to its ceiling (a malformed value is chosen, never inherited, so it
blocks after the usual attempts like any other over-ceiling value, `ex_interp` included). The
client's `Bad CVAR request` answer for a cvar it does not register still reads as 0.0, so an
absent cvar is not corrected on every poll. The violation log shows the player's value as
`0.000000` for these, since there is no number to print.

`tools/check_client_value.py` (Source Invariants CI) holds it, with seven mutation controls.

## 7.47

**An aborted match no longer leaves the net-slice flush running.** KTPMatchHandler fires
`ktp_match_aborted`, not `ktp_match_end`, on `.forcereset`, a second-half `.cancel` and an
abandoned pending half. This plugin had no handler for it, so after a `.forcereset` the 10 s
`ktp_net_flush <match> <half>` task kept closing engine net slices under the reset match for
the rest of the map, and every later `NETOBS_SNAPSHOT` carried the dead match id until the
next `ktp_match_start`: non-match play filed as a match half. The new handler stops the task,
sends one final flush only if a live half was being sliced (when it was not, `ktp_half_end`
already closed that half, and flushing again would file the play since then under it), writes
a `why=aborted` snapshot line and clears the match id and half. It does this for every
`reason`, so `abandoned_ot` (added by KTPMatchHandler for an abandoned overtime) is covered
without a change here.

**The match-handler forwards come from `ktp_matchhandler.inc`.** They were declared by hand
with untagged parameters, so a reordered or added parameter in KTPMatchHandler would have
compiled and been read silently wrong. The include is vendored in `include/` (CI builds with
it); `compile.sh` prefers a sibling KTPMatchHandler checkout and warns when the two differ,
as KTPHLTVRecorder already does.

**`hud_takesshots` is re-queried for every player at go-live.** It is enforced only in
competitive matches, and KTPMatchHandler sets the competitive flag just before
`ktp_match_start`. Until now nothing re-checked it at that moment, so the standard rotation
could take up to about 19 s to reach it in the first live half. One query per settled player,
counted by the silent-client tripwire like any rotation query.

**Removed `gs_enforcing_cvar`.** It was meant to skip the echo of this plugin's own
correction, but it was set one frame after that response had already been handled, so the
only thing it could ever skip was another plugin's query response for the same cvar.

A comment said Discord alerts are off by default; `ktp_cvar_discord` defaults to `1`.

`tools/check_match_forwards.py` holds all of the above, each rule with a mutation that must
fail it, and runs in Source Invariants.

## 7.46

**`cl_upspeed` is now observed, and nothing else changes.** The DoD client registers it, 7.13
dropped it from enforcement, and no value has been ruled since -- so whether anybody runs a
non-default value is simply unknown, and an enforcement decision needs that number first.
One query at settle, logged as `NETOBS_CVAR`, same tier as `cl_cmdbackup`: no correction, no
`.ready` effect, no entry in `gs_cvars`. Enforcement stays an operator ruling and this is not
a step toward one; if the answer is nobody, there is nothing to rule on.

The observe-only tier carries no publication obligation, which is what makes this reversible:
`tools/check_published_cvars.py` compares `gs_cvars` against the public list by name in both
directions and never reads `gs_observe_cvars`. `tools/test_check_published_cvars.py` now pins
that in both directions, so a future change that starts reading the observe table fails there
rather than turning an observation into a doc edit nobody expected.

Coordination workstream `netcode-player-settings`.

## 7.45

**Net slice flush every 10 s, was 60.** The engine's server-wide `net:` windows are 10 s, so each
client slice now sits on exactly one of them; a respawn wave is ~8 s, so a chat complaint typed
after respawning points at the slice it follows; and a 3 s stall is 30% of a slice instead of 5%,
where the p95 cannot miss it. About 6x the rows of 7.44 (about 2,900 per 12-player match). Ruled
2026-10-24 (drew). Coordination workstream `netcode-player-settings`.

## 7.44

**`ktp_net_flush` every 60 s while a half is live.** 7.43 closed the engine's per-client net slice
(KTP-ReHLDS #48/#49) only at match start, half end and match end, so a half was one row per player.
A complaint in chat at minute 14 could not be read against that player's own numbers for minute 14.
From 7.44 a global task issues `ktp_net_flush <match> <half>` every 60 s from `ktp_match_start`; the
half-end and match-end flushes cancel it and close the last partial minute. Rows keep the same
`half` label, so a half is the sum of its minutes. About 20 lines per player per half; nothing else
changes. Coordination workstream `netcode-player-settings` (FINDING_chat-anchors_20261024.md).

## 7.43

**NETOBS_SNAPSHOT: the net cvars the rotation already polls are now persisted.** The plugin has
queried `cl_updaterate`, `cl_cmdrate`, `rate`, `ex_interp` and `fps_max` every few seconds since
7.3x and kept nothing but violations. One `event=NETOBS_SNAPSHOT` line per player now carries all
five, with `lc`/`lw` from the lag-comp sample: when the five are first complete, on every later
change, and at match start / half end / match end with the match id and half. The boundaries
come from KTPMatchHandler's `ktp_match_start`, `ktp_half_end` and `ktp_match_end` forwards.

**The same boundaries issue `ktp_net_flush <match> <half>`** (KTP-ReHLDS `net_client:` slice:
per-client frame-time and packet-gap histograms, cmd loss, interp rewrites, stale-delta count),
so the engine's per-client numbers and the client's declared settings share a half label. The
flush at match start is labelled `prelive` and holds warmup.

Log-only. Enforces nothing. Coordination workstream `netcode-player-settings`.
## 7.42

**A `ex_interp` below the floor is corrected and continues -- it never becomes a block, so it cannot
refuse `.ready`.** Operator ruling on issue #22. `0.009` was this cvar's floor until 7.38 moved it to
`0.01`, so a value that had been legal for years became a violation overnight; three corrections the
client did not take, and the player was blocked. That was cosmetic until 7.41 gave the blocked state
to KTPMatchHandler, and from 2026-09-15 it silently stopped matches from starting.

- **The floor stays `0.01`, and correction is unchanged up to `MAX_ENFORCE_ATTEMPTS`.** The cvar is
  still validated, still corrected with the bound's own table string, still logged. What is dropped is
  only the escalation at the third attempt, and only for this cvar below this bound. Corrections stop
  there, exactly as the blocked path stops them -- so a client that really is filtering stuffcmds now
  keeps playing at a sub-floor `ex_interp`, uncorrected and unblocked. That is the ruling's cost, and
  it is the trade against a legal value stopping matches.
- **`gb_filterstuff_warned` is never set for it**, which is the whole mechanism: that flag is what
  `ktp_cvar_get_blocked` reports and what the match handler refuses `.ready` on. The native, the
  bridge contract and the three reset sites are untouched, so every other cvar blocks exactly as
  before.
- **Scoped to the floor, not the cvar.** `ex_interp` above its `0.05` ceiling still blocks. A ceiling
  value is chosen; a sub-floor one was inherited from the old bound, and that is the difference the
  exemption is paying for.
- **`INTERP_UNCORRECTED`** replaces `FILTERSTUFF_BLOCKED` for this case, once per streak, with the
  same fields. A player who was going to be blocked is now told, in chat and console, that the
  corrections are not reaching them and what to type -- without the "you cannot ready" language,
  which would no longer be true. The global "has blocked cvar enforcement" announce does not fire.
- **The 7.41 pre-stage canary now needs both tokens.** 7.41 says to check the fleet logs for
  `FILTERSTUFF_BLOCKED` spread across many SteamIDs on one cvar before staging. `ex_interp` floor cases
  log `INTERP_UNCORRECTED` from here, so grep for both or that canary goes quiet on exactly the cvar
  that caused this.
- **`tools/check_blocked_bridge.py` holds the new shape**: the branch exists, carries `!ceiling`,
  returns, never touches the flag, sits before the BLOCKED branch, and debounces on
  `== MAX_ENFORCE_ATTEMPTS`. Each rule has a mutation control, including one that moves the branch
  below the BLOCKED branch -- present, and inert.

## 7.41

**A client blocking cvar corrections can no longer ready up for a match.** Operator ruling
2026-09-13. Until now the BLOCKED branch warned the player and announced "cannot participate until
fixed", and nothing enforced it. This plugin now reports the state; KTPMatchHandler (0.10.172)
refuses `.ready` on it. Scrims and pubs are unaffected, and that scope is the match handler's
setting (`ktp_blocked_cvar_match_types`), not this plugin's.

- **Added `ktp_cvar_get_blocked(id, cvar[], cvarLen, required[], requiredLen)`** and the
  `ktp_cvar_checker` library, registered in `plugin_natives`. It returns how many enforced cvars the
  player is blocking and fills in the first one's name and the value to type. A player is blocked from
  the moment the BLOCKED branch fires until that cvar answers in range (a hand fix clears it on the
  next query) or the player disconnects. Bots and HLTV are never reported.
- **Blocks survive a map change for the same player.** Halftime and every OT round change level,
  and `client_putinserver` used to clear the state, so a blocked player could ready in the first
  10-50 s of the next half before three wrong answers flagged them again. `client_disconnected`
  (now reading `drop`) keeps the blocked cvars when `drop` is false (a map change, per KTPAMXX
  `SV_InactivateClients_RH`) and records the authid; `client_putinserver` keeps them only for that
  authid. A real disconnect (`drop` true, `SV_DropClient`) or a different player clears everything,
  as before. A carried block still clears on that cvar's next in-range answer, so it cannot outlive
  a fix by more than one query cycle. Shared authids (`STEAM_ID_LAN`, `VALVE_ID_LAN`,
  `STEAM_ID_PENDING`) never carry, since they cannot tell two players apart.
- **`hud_takesshots`' competitive-only gate moved into `fn_takesshots_exempt()`**, called by both
  `fn_enforce_cvar` and the native. A player blocked on it during a competitive match is not reported
  once `ktp_match_competitive` drops to 0, the same moment enforcement stops.
- **The BLOCKED branch records the value it told the player to type** (`gs_blockedRequired`), so the
  match handler shows the same string.
- **Text.** Once blocked, this plugin stops re-sending the correction, so `cl_filterstuffcmd 0` on its
  own leaves the value wrong. The chat lines now give both commands and say the match plugin refuses
  `.ready` (`cl_filterstuffcmd 0; <cvar> <value>`, which works typed as shown); the console and
  broadcast lines say "cannot ready for a match" rather than "cannot participate". The `%.6f`
  player-value lines are unchanged.
- **A wrong BLOCKED now costs more.** It used to be a chat line; it now keeps the player out of
  matches until the cvar answers in range. A cvar the client does not register answers
  `Bad CVAR request` (0.0) forever, which is the 7.40 class. Before staging, check the fleet logs for
  `FILTERSTUFF_BLOCKED` spread across many SteamIDs on one cvar. The match-side kill switch is
  `ktp_blocked_cvar_match_types 0`.
- **New CI gate `tools/check_blocked_bridge.py`** (Source Invariants): the library, native and title
  names the handler looks up, the native reading the flag through the shared gate, the BLOCKED branch
  recording the value, and the flag being cleared at exactly connect, disconnect and the in-range
  answer. Each rule has a mutation control that must fail. `check_published_cvars.py` now reads the
  `hud_takesshots` tokens from `fn_takesshots_exempt`.

## 7.40

**Removed five enforced cvars the DoD client does not have:** `fastsprites`, `gl_nobind`,
`gl_nocolors`, `gl_playermip`, `r_luminance`.

A query for a cvar the client never registered comes back as `Bad CVAR request`. That reply parses
to `0.0`, all five were enforced at `0`, so every client passed and nobody was ever corrected. They
enforced nothing; removing them changes nothing a player can do.

Evidence, gathered before the change:
- None of the five names is anywhere in the raw bytes of `hw.dll` or `client.dll`. The same scan
  found its controls: `ex_interp`, `gl_overbright`, `r_traceglow`, `cl_nodelta`.
- Zero violations for any of the five across the fleet log corpus, where `gl_overbright`,
  `r_traceglow` and `gl_picmip` all have non-zero counts.

`gl_clear`, `s_show`, `cl_showevents`, `gl_d3dflip` and `gl_monolights` stay. Their names are in the
client binary, but so is `cl_nodelta`'s, and it still answers `Bad CVAR request` — presence settles
nothing, so they need their own evidence before anyone removes or trusts them.

- `TOTAL_CVARS` 37 -> 32, `MIN_MAX_CVAR_START` 30 -> 25, `HUD_TAKESSHOTS_INDEX` 13 -> 9,
  `M_PITCH_INDEX` 14 -> 10, `PRIORITY_CVARS_COUNT` 15 -> 13 (`r_luminance` and `gl_nocolors` were
  priority), standard tier 22 -> 19. `ALT_VALUES_COUNT` is unchanged: all five were exact-value cvars.
- Priority rotation ~4.5 s -> ~3.9 s, standard ~22 s -> ~19 s, full initial sweep ~12.1 s -> ~10.6 s.
- Every index now fits in `g_deferPending`. `g_deferPendingHi` and the `< 32` split stay, so the
  table can grow again without re-deriving the bitmask.
- **New CI gate `tools/check_cvar_tables.py`** (Source Invariants): table lengths against their
  `#define`s, `HUD_TAKESSHOTS_INDEX` / `M_PITCH_INDEX` naming the right cvar, priority names present in
  `gs_cvars`, range floors not above ceilings, the defer bitmask capacity, the README tier counts and
  lists, and a refusal list of cvars known absent on the DoD client. The shape rules carry mutation
  controls that must fail for that rule. It does not pin values: two entries swapped inside one table
  keep every count and pass it.
- The published cvar list (`afraznein/KTP_Documentation`) drops the same five; the `Published CVARs`
  check stays red on this change until it does.

### Fixed — BLOCKED lines hid the digit that decided the verdict

`FILTERSTUFF_BLOCKED` logged the player's value with `%.2f`, so a player stuck at `0.008999` (under
the `ex_interp` floor of `0.01`) logged as `0.00` — measured on the fleet logs 2026-09-13. The
player-facing BLOCKED chat line had the same `%.2f`, and the console line `%.3f`, which AMXX's
truncating `%f` turns into `0.008`. All three now use `%.6f`. It still truncates the float32 the
client reported (`0.009` prints as `0.008999`), but it can no longer drop a whole decimal place.

`tools/check_enforce_roundtrip.py` pins it: every call in the BLOCKED branch of `fn_enforce_cvar`
that renders `valueFromPlayer` must use a precision at least three digits beyond the longest bound
in the tables, with a mutation control that reverts the log line to `%.2f` and must fail. The
per-violation correction log, chat announcement and Discord embed keep `%.3f`; they are not BLOCKED
lines and are unchanged here.

## 7.39

**`cl_bob` ceiling 0.011 -> 0.01.** Operator ruling 2026-09-09. The enforced upper bound in
`gs_altvalues` was 0.011; it is now 0.01.

The 7.35 note below argued the ceiling should stay 0.011 because the question was a truncation
one rather than a precision one. That reasoning is superseded by the ruling, not refuted -- it is
left in place because it explains why the value sat where it did.

**Nobody is corrected by this today.** `cl_bob` corrections recorded across the fleet: zero, ever;
the published default is 0.005, well under both bounds. The change closes the gap between the
enforced ceiling and the published one rather than altering anyone's play.

## [7.38] - 2026-09-08

### Fixed — the enforcement write-back sent a value that failed its own bound

`fn_enforce_cvar` corrected a client with `client_cmd(id, "%s %.3f", name, bound)`.
AMXX's formatter (`amxmodx/format.cpp`, `AddFloat`) truncates every digit —
`val = (int)(fval / tmp)`, no rounding — so any bound whose float32 sits just
under its decimal value went out one digit short. `0.01f` is `0.0099999998` and
was sent as **`0.009`**; the client stored and re-reported `0.009`; `0.009 < 0.01`;
and after `MAX_ENFORCE_ATTEMPTS` the player was announced fleet-wide as
`FILTERSTUFF_BLOCKED` — for the value this plugin had just given them.

The 7.22 "IEEE 754 float precision" change did not fix it. Moving the `ex_interp`
floor `0.01 → 0.009` moved the problem: `0.009f` is `0.0089999996`, sent as
**`0.008`**, still below the floor. `lightgamma 1.81 → 1.809` only worked because
`1.809f` happens to round *up*. Measured on the fleet 2026-09-07: **100 of 285**
`FILTERSTUFF_BLOCKED` lines name `ex_interp`.

It is also FPU-dependent. KTPAMXX is built `-m32` with no `-mfpmath=sse`, so the
formatter runs on x87 with 64-bit intermediates, where `tmp *= 0.1` accumulates
differently: `0.5` prints as `0.499` and `89` as `88.999` — values that are exact
in float32 and print correctly under SSE. `cl_bobup 0.5` started looping on the
2026-07 core rebuild (11 corrections and BLOCKED lines across three hosts, none
before); `cl_pitchdown`/`cl_pitchup 89` are the same shape, latent only because
nobody has run them out of range. A core cut can move any bound from "safe" to
"loops", which is why the gate below models both FPU modes.

**The fix is the mechanism, not the values.** The write-back is now the bound's
own table string — `gs_calvalues[]`, `gs_altvalues[]` or `inverse_p`, verbatim —
which is what the `m_pitch` branch had already done by hand since 7.18. Identical
strings parse to identical floats (`floatstr` is `(float)atof` on both sides), so
the bare `<` / `>` and the `FLOAT_PRECISION` compares are exact at any magnitude
and no tolerance is needed anywhere. The compare was never the bug; an epsilon
would have excused `0.0095`, the wrong direction.

- The defer queue carries **which** bound was crossed (one bit per range cvar in
  `g_deferCeiling[]`, cleared with the pending masks on slot recycle, disconnect
  and drain) instead of a float copy of the bound. `g_deferCalValue[]` is gone.
- `fn_enforce_cvar` has one `Float:` parameter left — the player's own value — so
  no format string in it *can* render a bound as a float.
- The same string goes into every message that tells the player what to type:
  the BLOCKED chat and console text, the audit log, the fleet announcement and the
  Discord embed. The console instruction used to read `m_pitch 0.021`, and NY
  logged 37 corrections consistent with players typing exactly that. The
  player's *observed* value is still rendered with `%.2f`/`%.3f`; it is
  informational, never something the player is told to type, and carrying the
  raw string through the defer queue was not worth a per-slot string table.
- `FCOS_LANG_LOG_ENTRY`'s KTP-value placeholder is `%s`.

### Changed — `ex_interp` floor `0.009 → 0.01`

The public cvar list tells players *"Set 0.01"* while the plugin enforced 0.009 —
the doc and the enforcement disagreed, and the enforcement is what stranded a
quarter of corrected players one packet short. 0.009 was never a considered value:
it was the 7.22 nudge around the truncation defect above, and it did not even
work (it truncated to `0.008`). With the string write-back the intended value
round-trips, so the nudge is gone.

`0.01` is one packet at `cl_updaterate`'s floor (`1/100`), the largest interval in
the enforced band — not `1/sv_maxupdaterate` (`1/120 = 0.0083`, which is under one
packet for a client at 100). `tools/check_interp_pairing.py` now asserts
`ex_interp floor >= 1 / cl_updaterate floor` as exact decimals, with a control
that the old 0.009 fails it, so a future rate change fails CI rather than
silently stranding the floor. The value stays a **fixed table string**: deriving
it per client at runtime would format a float back into a string, which is the
defect this release removes.

A consequence for the v7.35 pairing check: an in-band pair can no longer read
`NETOBS_INTERP_LOW`, so that line now marks only the window between a client's
arrival and its correction.

**Not changed, flagged for a ruling:** `lightgamma` floor stays `1.809` (its float32
rounds up, so the 7.22 nudge did work; 1.81 vs the community's 1.8 is a policy
question, not a precision one) and `cl_bob` ceiling stays `0.011` (truncation
never exceeds a ceiling, so it never looped; 0.01 would be cosmetic).

### Added — `tools/check_enforce_roundtrip.py`, run by the Source Invariants workflow

Reads both tables out of the `.sma` and runs **every bound** through the write-back
the source actually uses, on both FPU models, asserting each reparses to satisfy
its own bound under the same predicate the Pawn applies (`FLOAT_PRECISION` or
string-equal for exact cvars, bare compare for ranges). The formatter model is a
transcription of `AddFloat` with per-operation rounding to a 53- or 64-bit
significand, validated against a C build of the real function in `-m32`,
`-mfpmath=387` and `-mfpmath=sse` modes, and pinned in CI to three measured
outputs (`0.01 → 0.009`; `0.5 → 0.500` on SSE, `0.499` on x87) so a model that
cannot reproduce production cannot vouch for it.

Mutation-tested: against the 7.37 source it fails 18 checks, four of them
round-trip rows (`ex_interp`, `cl_bobup`, `cl_pitchdown`, `cl_pitchup` — `m_pitch`
was already a string there); with only the `client_cmd` reverted to `%.3f`/`%d`
on top of this change it fails 8, six of them rows (both `m_pitch` signs join).
The full table is printed on every run.

### Removed — `cl_nopred` / `cl_nodelta` observe-only queries

Both answered `Bad CVAR request` on **4,446 of 4,446** observe queries in the
fleet logs: the DoD client does not register them, so the query cost two
round-trips per settle and logged nothing. `cl_cmdbackup` stays. Behaviour-neutral
for every player.

## [7.37] - 2026-08-30

Clears the four follow-ups recorded in #8's review. Three were real and are
fixed; the fourth was a re-check that came back clean and needed no change.

### Fixed — `ex_interp` pairing compares against the EFFECTIVE packet interval

`fn_netobs_eval_interp` computed `need = 1.0 / cl_updaterate` — the interval the
client *asked* for, not the one the engine will serve it. ReHLDS
(`sv_main.cpp`) derives `next_messageinterval` in two steps: `SV_ExtractFromUserinfo`
floors a sub-10 `cl_updaterate` to a flat `0.1`s, then `SV_CheckUpdateRate`
clamps into `[1/sv_maxupdaterate, 1/sv_minupdaterate]`, skipping either bound
whose cvar is `0.0` and repairing a nonzero-but-tiny one to `30.0`/`1.0` first.

Inside the enforced 100–120 band requested and effective coincide, so the case
7.35 was written for stayed correct the whole time. The case it *missed* is the
one the check most wants: a client at `cl_updaterate 200` with `ex_interp 0.006`
is served every `1/120 = 0.00833`s on a 120-cap server, so it is genuinely
inside one packet — but measured against the requested `0.005` it looked fine
and logged nothing. **Uncorrected clients are the entire population of
interest**, and they are exactly the ones sitting outside the enforced band.

**It cuts the other way too, and on this fleet that half is the bigger one.**
Measured on Atlanta 2026-08-30 (all five `dodserver.cfg`, with `sv_password` as
a positive control that the grep was reading the files): `sv_maxupdaterate 120`
and **`sv_minupdaterate 90`** — not the engine default of 10. So the effective
interval is pinned into `[1/120, 1/90]` = `[0.00833, 0.01111]` regardless of
what the client asks for. A client at `cl_updaterate 20` requests a 0.05s
interval and v7.35 compared `ex_interp` against that, so `ex_interp 0.02` — very
nearly twice the interval the engine actually serves — logged
`NETOBS_INTERP_LOW`. That is a false positive on an observation-only check, and
low-updaterate clients are precisely the uncorrected population this check
exists to look at. The down-clamp removes it.

New `fn_netobs_effective_interval()` mirrors both engine steps. The two server
cvars resolve lazily through `fn_netobs_serverrate()`, which returns `0.0` when
a pointer will not resolve — the engine already reads `0.0` as "this side does
not clamp", so an unresolvable cvar degrades to the old unclamped comparison
rather than erroring on a null pcvar. The `!= 0.0` guards are load-bearing in
their own right: without them a server that disables a bound divides by zero.

### Fixed — `INTERP_EPSILON` `1e-4` → `1e-6`

The epsilon guards float equality at the boundary (`ex_interp 0.01` vs `1/100`).
Representation error at these magnitudes is ~`1e-9`, so `1e-4` was three orders
of magnitude larger than the thing it was sized for, and excused any shortfall
under 0.1ms. `1e-6` closes that band and still clears representation error by
three orders.

**The log line moved with it:** `NETOBS_INTERP_LOW` formatted `ex_interp` and
`need` as `%.4f`, which cannot resolve a shortfall the new epsilon catches — a
0.05ms gap would have printed two identical numbers either side of a LOW
verdict, indistinguishable from a bug to whoever read the log. Now `%.6f`. The
gate derives the required precision *from* `INTERP_EPSILON` rather than
hardcoding it, so tightening the epsilon again cannot silently outrun the
format.

### Fixed — `fn_netobs_query_observed` missing the bot/HLTV guard

`fn_loopquery` carries `is_user_bot`/`is_user_hltv`; the observe-cvar one-shot
did not, so three queries went out to clients that cannot answer. Same guard,
same spelling.

#8's review called this "low reachability … it is the last statement in
`fn_start_monitoring`". **Statement position gates nothing, and that is not the
reason.** The real one, verified at source: `client_putinserver` returns for
bots and HLTV *before* it arms `set_task(10.0, "fn_start_monitoring", id)`, so
a bot never schedules this path for itself. But **that same early return also
sits before the v7.28 `remove_task(id)` block**, so a bot inheriting a recycled
slot does not cancel the previous occupant's pending task — and the plugin's own
v7.28 comment says disconnect cleanup cannot be trusted to have run. So there is
a real if narrow path: human connects, disconnect cleanup misses, a bot fills
the slot inside 10s with `gb_StopChecking` still false, and the task fires
against a bot. The guard closes a slot-recycle race, not a style gap.

Severity stays low: `CPlayer::Connect`/`Disconnect` in KTPAMXX both flush
pending queries and run for fake clients in extension mode, so an unanswered
query self-heals at the bot's next connect rather than leaking.

### Verified, no change — Published CVARs gate

#8's fourth follow-up asked whether the observe-only cvars (`cl_nopred`,
`cl_cmdbackup`, `cl_nodelta`) would trip the Published CVARs gate if they ever
reached `KTP Cvar List.md`. Re-checked against the live doc on this commit:
`tools/check_published_cvars.py` reports 37 enforced on both sides, 5 tunable,
no contradiction, control cvar found — enforced and published agree. The three observe cvars are deliberately
outside `gs_cvars`, so the gate does not see them at all — they only become a
concern the day someone publishes them, and then they must land under a
`PLAYER_TUNABLE_HEADING` match. Recorded here rather than fixed, because there
is nothing to fix yet.

### Added — source-invariant gate (no Pawn test harness exists)

`tools/check_interp_pairing.py`, wired into a new `Source Invariants` workflow.

**This repo has no Pawn test harness and this is not one.** Plugin logic cannot
run outside a live AMXX server, and building an `.amxx` to test against would
churn an md5 pinned to a review. The gate does the two things possible without
a runtime: it asserts the shipped source still carries each fix above (revert
any one and it fails), and it pins the clamp arithmetic against a transcription
of `SV_CheckUpdateRate`, with the engine source quoted inline so the
transcription is auditable. A transcription cannot prove the Pawn agrees with
it — the source half is what ties the Pawn to the intent, by requiring it to
call the helper rather than open-code a divide. `INTERP_EPSILON` is read from
the `.sma` rather than retyped, so the two halves cannot drift apart.

It also closes the version-lockstep hole #9 was opened for. The version is
written in three places — `PLUGIN_VERSION`, the `.sma` header banner, and
README — and only the first two were ever compared to each other. All three are
now checked against each other, verified by desyncing README and watching it go
red.

Two things the gate asserts that the arithmetic half structurally cannot: the
**clamp direction in the Pawn** (`*rate` is an interval, so `sv_maxupdaterate`
is its *lower* bound raised with `<` and `sv_minupdaterate` its *upper* bound
lowered with `>` — invert either and Part 2 still passes, since Part 2 only
pins direction in its own transcription), and the `!= 0.0` guard **on the same
divisor as each divide**. A counting assertion cannot do the latter: the helper
contains four `!= 0.0`, two sanitize and two clamp, so a `count >= 2` passes
with both clamp guards deleted — and an unguarded divide here does not raise,
it yields `+inf`, which marks every client LOW silently.

Comments are stripped before matching. That is load-bearing, not tidiness:
these patterns match prose as readily as code, so a comment reading
"`%.6f`, not `%.4f`" tripped the precision check, and a comment quoting the old
`need = 1.0 / float(updaterate)` to explain the defect would make the negative
assertion report that defect as present. A comment describing a fix must not be
able to fail the check for that fix.

Every assertion carries a positive control, since a regex that stops matching
reports "clean" identically to a codebase that is clean. Verified in both
directions rather than just green-on-HEAD: run it against pre-7.37 source and
each reverted fix reports individually. Each assertion was also mutation-tested
against a deliberately broken copy — inverted clamp operators, a dropped guard,
a reverted format string, a changed sanitize constant, a removed floor — and
each mutation is caught by the assertion that names it. A missing helper is reported as a
reverted fix, **not** as a broken parser — those two diagnoses send a reader to
opposite places, so the gate distinguishes them deliberately (only the control
functions, which predate the gate, treat absence as parser breakage).

## [7.36] - 2026-08-30

### Fixed — zero userinfo reads inside `client_infochanged` (fleet name-corruption mitigation)

`client_infochanged` made four found `get_user_info()` reads (`cl_lc`, `cl_lw`,
`rate`, `cl_updaterate`). KTPAMXX core executes the forward while it still holds
a pointer to the player's name inside KTP-ReHLDS's 4-slot rotating info-value
buffer (`INFO_MAX_BUFFER_VALUES = 4`; with REHLDS_FIXES the rotation advances
only on a FOUND key), and copies from that pointer into its per-player name
cache only after the forward returns. The name read takes one slot; it survives
only if at most 3 further found reads happen before the copy — counting
subsequent found reads across ALL plugins running the forward, per event, which
is the convention every count below uses. `admin.sma` reads
`name` first in the same forward, so 7.33's three reads sat exactly at the
boundary — a player carrying `setinfo _pw` (one more found read in admin.sma's
access check) could still corrupt — and 7.34/7.35's `rate`/`cl_updaterate`
reads crossed it for everyone: the 4th subsequent read (`rate`) recycled the
name's slot, and every `get_user_name()` consumer (match HUD, HudObserver's
feed, ktpleague.gg/servers) saw the player's name as their own rate, `100000`
or `100000.000000`. Engine/scoreboard names were never affected — only AMXX's
name cache.

The forward now performs **zero** userinfo reads: it validates the slot against
cached state and sets a per-player dirty flag. The existing priority rotation
task (repeating, 0.3s, already running for every monitored player) consumes the
flag and runs the old body — lagcomp transition diff, the netobs settle-retry,
the rate/updaterate diff, the interp re-eval — outside the forward, where no
stale buffer pointer is held. This also closes the residual 7.33 carried: a
`_pw`-carrying player's rename can no longer wrap the buffer via this plugin at
all.

Design notes:

- **`afraznein/KTPAMXX`#84 (core copies the name out of the rotating buffer
  before running the forward) is the permanent close for this corruption
  class** — it protects every plugin's reads, where 7.36 only takes this
  plugin's reads out of the shared per-event budget; any other plugin adding a
  `client_infochanged` read re-opens the class on a pre-#84 core. After the
  core wave, 7.36 remains as defence-in-depth and as cover for hosts still on
  an older core — do not revert the deferral because the core fix landed.
- **No new task, so nothing for the extension-mode activation clear to wipe.**
  `KTPAMX_ReloadPlugins` clears the task manager after forwards run and before
  `plugin_cfg` — a one-shot `set_task` armed from a forward can vanish
  silently, losing the deferred sample. The carrier here is the already-armed
  repeating rotation task; the pending sample is a plain per-player bool that
  persists until a tick consumes it. If the rotation tasks themselves are ever
  wiped, the plugin's whole per-player state (cached baselines included) resets
  with them — there is no partial-loss mode where a baseline survives but the
  pending sample does not.
- **Disconnect race:** `client_disconnected` clears the flag and sets the stop
  sentinel; the rotation handler additionally gates on `is_user_connected`. A
  slot recycled before the next tick has the flag cleared in
  `client_putinserver`, so a sample can never cross players.
- **Re-change race:** the flag is level-triggered — the deferred read sees
  current userinfo, so multiple edits inside one 0.3s tick coalesce into one
  diff against the cached baseline. A value that flips and reverts within a
  tick logs nothing; any transition that persists still logs (the transition is
  the signal, including a flip back to 1/1).
- The settle-retry semantics are preserved verbatim: a netobs read that failed
  at settle is retried on the next consumed change instead of silently
  disabling the slot for the session.

No enforcement change, no new queries, no new cvars. Observation latency for
`LAGCOMP_CHANGED`/`NETOBS_CHANGED` moves from immediate to at most one 0.3s
rotation tick.

## [7.35] - 2026-08-29

### Added — the ex_interp / cl_updaterate pairing check

`NETOBS_INTERP_LOW` fires when a client's `ex_interp` sits below one packet
interval (`1/cl_updaterate`), leaving it with no newer snapshot to interpolate
toward. `NETOBS_INTERP_OK` fires on recovery.

This is the first check here that looks at a **relationship between two cvars**
rather than at one cvar alone, and the gap is real: enforced ranges are
`cl_updaterate` 100-120 and `ex_interp` 0.009-0.05, so a client at updaterate 100
with `ex_interp` 0.009 satisfies both rules while sitting under the 0.010
interval. Every cvar here is validated in isolation, so nothing compared them.

**It costs no additional queries.** 7.34 tried to read `ex_interp` from userinfo,
where it does not exist. It has always been reachable on the *query* path: it is
already a monitored range cvar and already a priority cvar, so it arrives on the
initial sweep and refreshes on the ~4.5s priority rotation. The check hooks
`fn_checkaltallowed`, which every range cvar already funnels through.

Only transitions log — at rotation cadence an undebounced warning would write
~13 lines a minute per affected client, forever.

The index is derived from `gs_cvars` at init rather than hardcoded. Indices here
have shifted on most tier edits (7.13, 7.24, 7.25, 7.30) and a stale constant
would silently point the check at a different cvar; if `ex_interp` ever leaves
`gs_cvars`, init logs that the check is inert instead of failing quietly.

### Added — observe-only cvars

`cl_nopred`, `cl_cmdbackup` and `cl_nodelta` are queried once at settle and logged
as `NETOBS_CVAR`. They are held **outside** `gs_cvars` deliberately: everything in
that array is validated against `gs_calvalues` and corrected, and these have no
defensible enforced value. The v7.25 enforcement boundary is unchanged — this
observes what players run without making them run something.

They use their own query callback rather than `fn_querycvar`, so non-enforced
values never touch the path that validates and corrects.

Their effect on the silent-client tripwire is asymmetric, and both directions are
worth stating. **Send side:** they are not counted by `fn_note_query_sent`, so an
unanswered observation never counts against a client. **Response side:** it is not
isolated. `client_cvar_changed` calls `fn_note_response` unconditionally before
the dedup mark is read, so an observe response resets the global unanswered
counter, and during a silence stretch also both tier counters. The plugin cannot
suppress that from its own callback.

The practical effect is bounded: a client answering these but no enforcement
queries gets its counters zeroed three times at settle, then the queries stop —
they are one-shot — and both counters re-accumulate on the rotations. It delays a
silence alert by at most roughly a minute, once per map, and is not a durable
bypass. (Both tripwires are alert-only; neither kicks.)

### Known follow-ups

`need` divides by the **requested** updaterate. The engine clamps the effective
interval to `[1/sv_maxupdaterate, 1/sv_minupdaterate]`; inside the enforced
100-120 range these coincide, but a client at `cl_updaterate 200` with `ex_interp
0.006` logs nothing while its effective interval is genuinely below one packet.
`INTERP_EPSILON` at `1e-4` also leaves a sub-0.1ms blind band that `1e-6` would
close.

## [7.34] - 2026-08-29

### Added — netcode observation (log-only, nothing new enforced)

`rate` and `cl_updaterate` are now read from userinfo alongside the 7.33
`cl_lc`/`cl_lw` sample, and a mid-session edit to either logs `NETOBS_CHANGED`
off the same `client_infochanged` forward. The query rotation would eventually
notice, but only after up to a full cycle; the userinfo path is instant and
costs no queries.

These two are worth watching because the engine consumes them directly. In
`SV_UserinfoChanged`, `rate` sets `cl->netchan.rate` and `cl_updaterate` sets
`cl->next_messageinterval` — the client's bandwidth cap and packet cadence,
which is what a `choke`/`drops` investigation needs to correlate against.

What gets logged is the **requested** value, not the granted one: `rate` is
clamped into `MIN_RATE`/`MAX_RATE` and `cl_updaterate` is floored at 10 before
either takes effect. A logged value outside those bounds is a real fact about
what the client asked for, and not what the server gave it.

A once-per-map `NETOBS_SAMPLER_OK` liveness line ships for the same reason
7.33's does: silence from an exceptions-only check is indistinguishable from
silence from a check that is not running.

### Not included — the paired ex_interp check, and why

An earlier draft of this version added `NETOBS_INTERP_LOW`, warning when
`ex_interp` was below `1/cl_updaterate`. It was removed before release for two
independent reasons, recorded here so it is not re-attempted the same way:

- **`ex_interp` is not a transmitted userinfo field.** The engine's
  `g_info_important_fields` table (`rehlds/engine/info.cpp`) is exactly `name`,
  `model`, `topcolor`, `bottomcolor`, `rate`, `cl_updaterate`, `cl_lw`, `cl_lc`,
  `*hltv`, `*sid`, `_vgui_menus`. `get_user_info(id, "ex_interp", ...)` therefore
  returns empty for every player, the guard would treat it as unset, and the
  check would never have fired — a feature that looks shipped and does nothing.
  Reading it requires the cvar query path, where it already lives as a monitored
  range cvar.
- **The behavioural claim was unsupported.** The draft asserted that such a
  client extrapolates. `RESEARCH_NOTES.md` and
  `KTPInfrastructure/docs/netcode/CVAR_RECOMMENDATIONS_1000TICK.md` both already
  record that game clients control `ex_interp` entirely client-side with no
  server-imposed floor or ceiling, and that the one buffer formula in the tree
  (`1/updaterate + 0.05`) belongs to HLTV proxy code stuffing a value at
  spectators — which says nothing about game clients.

The underlying observation still stands and is worth a follow-up: the enforced
ranges are `cl_updaterate` 100-120 and `ex_interp` 0.009-0.05, so a client can
satisfy both rules with a ratio that is inconsistent, because every cvar here is
validated in isolation and nothing compares two of them.

### Notes

The sampled-yet-or-not gate is a `bool`, deliberately, and the sentinel on the
cached ints must never be compared against. `cl_updaterate` is `str_to_num` of a
client-settable userinfo string, so `setinfo cl_updaterate -1` reproduces any
negative sentinel exactly — a value gate would let a player switch their own
observation off, silently, for a whole session. `LAGCOMP_UNKNOWN` gates safely
only because `fn_lagcomp_read` can return nothing but 0..3.

A sample that fails at settle retries on the next userinfo edit rather than
dead-ending, so a slot cannot be left permanently unobserved by one bad read.

Known limitation: enforcement corrections to `rate`/`cl_updaterate` also change
userinfo, so a `NETOBS_CHANGED` line is not by itself proof the player initiated
the change.

An absent userinfo key parses as `0`, and `0` here would read as a real and
alarming value rather than "not supplied", so the reader returns false on an
absent `rate`/`cl_updaterate` rather than caching a zero. Same trap 7.33
documented.

No enforced value, range, or tier changed. The monitored set is still 37, still
15 priority + 22 standard.

## [7.33] - 2026-08-26

### Added
- **cl_lc / cl_lw observation — log-only, deliberately NOT enforcement.** The
  v7.25 removal of both from enforcement stands: either flag at 0 is a strict
  self-handicap on the shooter, and permitting it was a player-facing decision.
  What changed is visibility. The engine skips lag compensation entirely when
  either flag is 0 (`SV_SetupMove` returns before any rewind), and an **absent**
  userinfo key parses as 0 (`SV_ExtractFromUserinfo`), so a player can be
  playing with zero lag compensation on their own shots without ever touching a
  cvar — a leading candidate for recurring "not hittable / inconsistent"
  reports. The plugin now reads both flags straight from userinfo (the same
  string the engine parses — no `query_client_cvar` traffic, no tier-array
  changes) once at monitoring start, and re-reads on `client_infochanged`,
  logging only on an actual transition.
- Log events, all structured key=value in the house style:
  - `LAGCOMP_OFF` — initial sample found lc/lw not both 1
  - `LAGCOMP_CHANGED` — a sampled player's flags flipped mid-session (includes
    `prev_lc`/`prev_lw`; a flip back to 1/1 logs too — the transition is the
    signal)
  - `LAGCOMP_SAMPLER_OK` — once per map **load**, from the first sampled
    player, whatever their values. An exceptions-only feature that silently
    breaks is indistinguishable from a fleet with no exceptions; this line is
    the liveness proof. Keyed on a `plugin_init`-reset bool, not the map name:
    halftime and every OT round changelevel to the *same* map, and
    extension-mode globals survive the changelevel, so a name compare would be
    silent for exactly the halves that matter.
- **Volume: a 1/1 player (the normal case) writes zero log lines.** Per-player
  connect logging was removed in 7.21 over disk-write volume; this feature
  keeps that property. A connect wave costs one line per affected player plus
  the single per-map-load sanity line. `LAGCOMP_CHANGED` is bounded by the
  engine itself: userinfo dispatches are throttled to at most one per client
  per second (`SV_UpdateUserInfo` pushes `sendinfo_time` a second out), and
  sub-second flips that land back where they started coalesce against the
  cached state to nothing — so a client deliberately toggling can sustain at
  most ~1 line/s, and cannot amplify.
- Caveat, so a quiet log is read correctly: the transition path rides the
  ReHLDS userinfo hookchain (`ktp_userinfo_hook`). With that cvar at 0,
  `LAGCOMP_CHANGED` goes silent while `LAGCOMP_SAMPLER_OK` keeps reporting
  healthy — the heartbeat proves the sampler, not the transition path.

## [7.32] - 2026-08-09

### Changed
- The standard-tier cvar list is now **derived** at init as `gs_cvars` minus
  `gs_priority_cvars`, replacing a hand-typed 22-entry array. Adding, removing or
  re-tiering a cvar meant replaying the edit into a second list by hand, with
  nothing checking the two agreed — a cvar dropped from the typed list would be
  enforced by neither tier and go silent with no error. The two lists did still
  agree when this was written (verified 22/22, both directions); the change is to
  make them unable to disagree.

### Added
- Init logs a `CVAR TIER MISMATCH` line if the derived count is short, which
  means a `gs_priority_cvars` entry matches no name in `gs_cvars` — a typo or a
  half-applied rename, previously invisible. The consequence is a **silent
  demotion**: the real cvar still gets enforced, but from the standard tier
  (~22s) instead of priority (~4.5s), and the priority rotation spends one of its
  15 slots querying a name no client has.

### Removed — stale tracked plugin binary

`ktp_cvar.amxx` sat in the repo root at **7.7**, last touched 2025-12-21, while
source is 7.31 — twenty-four versions behind. Installation step 2 said "Copy
`ktp_cvar.amxx`", which resolves to that stale root binary whenever step 1's
compile is skipped or fails.

Build output belongs in the gitignored `compiled/` dir. Removed; installation now
uses `compile.sh` (matching the rest of the stack, replacing a raw `amxxpc`
invocation) and deploys `compiled/ktp_cvar.amxx`. A `/*.amxx` rule prevents
recurrence.

### Documentation

README corrections, all verified against `ktp_cvar.sma`. The monitored set was
re-checked item-by-item: 37 total, 15 priority + 22 standard, and the two lists
are exact complements — the 7.30 `cl_mousegrab` removal and its index shifts are
correctly reflected everywhere.

- The 22 standard cvars are now spelled out instead of deferred to "see source
  for full list". The priority list was already enumerated, so a player asking
  "what do you enforce?" had to read the source for half the answer.
- Added the `ktp_cvar_silent_tier_secs` row (default `90.0`, `0` disables). It
  was registered and consumed but named nowhere in the README, so the per-tier
  tripwire could not be tuned or disabled from the docs.
- Documented that `<configsdir>/ktp_cvar.cfg` is `exec`'d at plugin init — an
  operator-owned file that silently sources server cvars had no doc pointer.
- Installation now includes the language file. `compile.sh` stages only the
  plugin, so a clean install per the old steps printed raw `%L` keys.
- Requirements name `ktp_discord.inc` / `ktp_version_reporter.inc`; both live in
  the KTPAMXX include tree, not this repo.
- `/cvar` is registered for `say_team` too. Dropped "parallel" — the sweep chains
  one query per tick by design (the engine handles ~1 cvar callback per frame).

## [7.31] - 2026-07-18

Discord violation-batching correctness (no cvar-tier or enforcement changes).

### Changed
- Swapped the dead `<:ktp:…>` Discord emoji token for the current `<:KTP:1002382703020212245>` in the CVAR-violation embed title (the old one renders as raw text since 2026-07-17). Cosmetic; part of the fleet-wide emoji sweep.

### Fixed
- **Discord violation buffer is now per-player (CV-01).** The plugin batched violations for a grouped embed using a *single global* buffer (`g_discordPlayerName`/`g_discordCvarNames[]`/counts/etc.). Two players violating inside the same 5s `DISCORD_DELAY` window evicted each other: the second player's first violation flushed the first player's partial batch early and reset the buffer, so neither embed reflected the real set of violations. This is the common case at match start (everyone's cvars get swept and corrected at once), not an edge case. The buffer is now `MAX_PLAYERS`-sized parallel arrays indexed by slot (`g_discordPlayerName[MAX_PLAYERS+1]`, etc.), mirroring the existing per-player pattern used for enforcement/defer state. Slot reuse inside the window is still guarded by an authid re-check: if a recycled slot's buffered authid no longer matches the current occupant, the previous occupant's batch is flushed under *their* identity before the new one starts. `send_discord_violations` is now a thin task callback over an internal `flush_discord_violations(id)` that both disconnect and slot-reuse (`client_putinserver`) call directly, so a batch is never silently discarded.
- **Buffered name/IP refreshed on every violation (CV-02).** Previously the name/IP were copied into the buffer only when a *new* batch window opened; repeat violations from the same player inside an open window kept the name captured at batch start, so a mid-window rename showed a stale name in the eventual embed. Name/IP are now re-copied from `gs_logname`/`gs_logip` on every buffered violation (they're already fetched fresh by `fn_enforce_cvar` right before the call, so it's a copy, not a new lookup).

## [7.30] - 2026-07-11

Removed `cl_mousegrab` from enforcement (recurring player request; approved after a research pass).

### Changed
- **`cl_mousegrab` no longer enforced** — players may now run `cl_mousegrab 0` freely for comfortable windowed / multi-monitor play. It's a client-only SDL pointer-grab cvar: the server never reads it, and aim input comes from `m_rawinput`/cursor-recenter (not the grab), so it has **zero netcode/hitreg/aim surface**. It had been pinned to `1`, which confined windowed-mode players' cursor to the window (catching monitor corners, breaking on alt-tab + multi-monitor) and auto-corrected + chat-shamed anyone running `0`. The only retention rationale was MOSS compatibility — obsolete under KTPAntiCheat. Enforcing `1` also pushed players toward exclusive-fullscreen OpenGL, the AntiCheat's confirmed screenshot-blind mode, so enforcement actively worked *against* capturability. Edge cases (accidentally clicking out of the window mid-round) are pure self-handicaps — same class as the v7.25 `cl_lc`/`cl_lw` removal.
- Array bookkeeping (mirrors the v7.25 removal): `TOTAL_CVARS` 38→37, `MIN_MAX_CVAR_START` 31→30, `STANDARD_CVARS_COUNT` 23→22, `HUD_TAKESSHOTS_INDEX`/`M_PITCH_INDEX` shifted −1. Monitored set 38→37 (priority 15 unchanged; standard 23→22).

## [7.29] - 2026-07-08

Closes the selective-tier-blocking residual documented in 7.28.

### Added
- **Per-tier silence tripwire** - the 7.28 global counter resets on ANY response, so a client answering only one rotation tier (e.g. everything except the 0.3s priority tier, where the wallhack-relevant cvars live) never tripped it while that tier's cvars went unvalidated. Each tier now keeps its own unanswered counter, reset only by a response resolved to a cvar of that tier (full-list index mapped to tier at init). Time-primary threshold (`ktp_cvar_silent_tier_secs`, default 90s, 0 disables) with a 30-query minimum floor, same 60s join grace, latched once per streak per tier, and suppressed while the global total-silence alert is latched (total silence is the stronger signal). Emits `CVAR_TIER_SILENT` + a Discord audit embed naming the blocked tier. Alert-only. Remaining residual: per-NAME selective blocking within a tier.

## [7.28] - 2026-07-08

Closes CV-C1 from the 2026-07-06 assessment (the one bypass worth closing) plus the two hygiene items from the same review.

### Added

#### Silent-client liveness tripwire (CV-C1)
The plugin was completely blind to a client that simply never answers cvar queries: no callback fires, so there were zero logs, zero enforcement, zero tripwire — the single cleanest bypass of query-based checking. A per-player counter now tracks consecutive unanswered queries (incremented at every `query_client_cvar` site, reset by any response on either the query-callback or forward path). Crossing the threshold emits an audit log line (`event=CVAR_QUERY_SILENT sid=... name=... ip=... unanswered=... window_s=...`) and a Discord audit embed. **Alert-only** — matches the fleet's audit-first culture; no kick.

Threshold design:
- `ktp_cvar_silent_queries` (default **300**, `0` disables): at the steady cadence of 1 priority query/0.3s + 1 standard query/1.0s (~4.3 q/s), 300 consecutive unanswered queries ≈ **69 seconds of total silence** — over 15 full priority sweeps plus ~3 full standard sweeps with not one answer. Deliberately set past the 60s engine connection timeout so a genuinely dead connection is dropped by the engine before the tripwire fires; a query-blocking client keeps sending move packets, never times out, and always reaches the threshold.
- `ktp_cvar_silent_grace` (default **60.0** seconds after `putinserver`): a still-loading client's queries queue in the reliable channel and answer late — no alert inside the grace window.
- One alert per silent streak (latch clears on the first response or reconnect). Bots and HLTV never enter the query paths, so they can't trip it. Map changes re-fire `putinserver`, resetting counters and the grace anchor.

### Fixed

#### `putinserver` slot-recycle hardening
`client_putinserver` relied on the previous occupant's `client_disconnected` having cleared the per-player enforcement state. It now explicitly clears the enforcement-attempt/filterstuff-warned arrays, the defer bitmasks, the echo-suppression slot, and the new liveness state itself, and removes any tasks still keyed to the slot.

#### Steady-state responses validated twice
Every cvar response message is dispatched twice by the engine: once to the `query_client_cvar` callback (`fn_querycvar`) and immediately after to the `client_cvar_changed` forward (KTPReHLDS `SV_ParseCvarValue2` calls `pfnCvarValue2` then `pfnClientCvarChanged` back-to-back). At steady state both paths ran the trie lookup + validation — the defer bitmask made the duplicate harmless but ~2× the work. `fn_querycvar` now marks the response handled and the forward consumes the mark and skips. The dispatch order is deterministic (same engine call stack), so the dedup can't drop a genuine event; a stale mark (forward suppressed by AMXX's ingame guard) at worst skips one opportunistic validation that the next rotation query repeats. Echo-suppression semantics (`gs_enforcing_cvar`, the accepted 7.27 residual) are unchanged.

## [7.27] - 2026-07-06

Detection-latency + batching fixes from the 2026-07-05 full-stack review (P1 #15 + P2 items).

### Changed

#### Visual-cheat cvars promoted to the priority tier (P1 #15)
`r_fullbright`, `r_lightmap`, `r_luminance`, `gl_monolights`, `gl_nocolors`, `gl_overbright`, `gl_picmip`, and `r_drawentities` moved from the standard rotation (one cvar per second → full cycle ~31s) into the priority rotation. A 31-second worst-case check interval left comfortable room for a scripted toggle-peek-revert (bind fullbright/picmip on, peek, revert before the next check). The priority interval tightens from 0.5s to 0.3s so the enlarged 15-cvar priority set still cycles in ~4.5s — netcode cvars go from a 3.5s to 4.5s cycle while the visual set drops from 31s to 4.5s. Standard rotation shrinks to 23 cvars (~23s cycle). Per-player query load rises from ~3.0/s to ~4.3/s (the engine processes ~1 callback per client frame; well within budget).

### Fixed

#### ~7.5-second zero-enforcement window on every (re)connect
The initial sweep didn't start until 7.5s after `client_putinserver` — repeatable by reconnecting. It now starts at 1.0s, and the sweep queries in a priority-first order (`g_queryOrder`) instead of array-declaration order, so the cvars that matter are checked within the first few seconds rather than potentially sitting at the tail of an ~11s sweep. Queries to a still-loading client queue in the reliable channel and answer once in-game.

#### `/cvar` re-entrancy
Spamming `/cvar` stacked concurrent query chains sharing the single per-player `gi_cvarnumID` counter. A per-player in-progress flag now rejects overlapping sweeps ("check already in progress"); cleared on completion and disconnect.

#### Discord violation batch keyed on SteamID, not slot
New-player detection in the 5-second Discord batch window compared only the slot id — a slot reused within the window (disconnect + fast rejoin) would append the new occupant's violations under the previous player's name/SteamID. Now also compares the stored SteamID (the KTPFileChecker 2.6 pattern; this was the last plugin carrying the slot-keyed variant).

### Docs
- In-file header changelog was stale at 7.22 — entries for 7.23–7.26 reconstructed from git history.

## [7.26] - 2026-04-29

### Fixed

#### `r_glowshellfreq` enforced value `0` → `2.2` (the actual DoD engine default)
Players with the natural game default (`r_glowshellfreq = 2.2`) were being kicked by the cvar checker as "non-compliant" — a false-positive class. The original v7.24 (2026-04-28) rationale claimed enforcing `0` would *"disable the entire glow-shell rendering path that ESPs hooked"*, but that reasoning broke twice:

1. **DoD genuinely uses glow shells on flag carriers** — it's a gameplay element shipped by the game designers. Forcing clients to `0` changed what players see vs. what the game intended (flag-carrier shimmer disappears).
2. **No actual security benefit.** An ESP-script attacker would simply set `r_glowshellfreq = 0` along with everyone else — the previous "0" enforcement neither blocked attackers nor matched legitimate players.

##### What v7.26 actually does
- `gs_calvalues[28]` flipped from `"0"` to `"2.2"` (matches engine default).
- Inline comment block updated: gl_picmip stays at 0 (still defeats picmip wallhack — real security), r_glowshellfreq moves to 2.2 (integrity check only, catches autoexec overrides), r_traceglow stays at 0 (which IS its engine default — was never the issue).

##### Behavior change for players
- **Players at `2.2` (the natural default)**: previously kicked, now compliant. ✅ Improvement.
- **Players at `0` (had set it manually to comply with the broken old rule)**: now kicked. They'll see the new expected value `2.2` in the kick reason and need to remove `r_glowshellfreq 0` from their autoexec / config. One-time friction; resolves itself.
- **Players who never touched it**: no action needed. Default is already 2.2.

##### Source-of-truth references
- KTP CHANGELOG v7.24 itself acknowledged *"Default `r_glowshellfreq=2.2` and `r_traceglow=0`"* — the default value was correctly identified at the time, but enforcement deviated from it for a since-rejected security rationale.
- `KTP_Documentation/KTP Cvar List.md` updated in lockstep — was previously documenting the enforced `0`, now documents `2.2` matching the engine default.
- `docs/CVAR_RECOMMENDATIONS_1000TICK.md` already correctly stated `r_glowshellfreq = 2.2` as the natural default in its 1000-tick research notes.

##### What this does NOT change
- Other anti-cheat measures unchanged. KTPCvarChecker still enforces 30 exact cvars + 7 range cvars covering keyboard-look defeat (cl_pitchspeed et al.), wallhack defeat (gl_picmip), and the rest of the curated set.
- The enforcement loop, priority-cvar scheduling, and Discord alert path are untouched.

---

## [7.25] - 2026-04-28

### Removed — cl_lc and cl_lw out of enforcement (player-asked, no exploit surface)

Both cvars dropped from `gs_cvars[]` and `gs_priority_cvars[]`. Player choice now. Settings persisted from a previous server connection are honored; KTPCvarChecker no longer overwrites them.

#### Why this is safe (deep audit findings)

Source-traced every reference to `cl->lc` and `cl->lw` in KTPReHLDS:

| File:Line | Use | Effect when flag = 0 |
|---|---|---|
| `sv_user.cpp:1209,1228` | `SV_GetTrueOrigin`/`MinMax` early-return | Game DLL gets CURRENT positions (no rewind) |
| `sv_user.cpp:1284,1492` | `SV_MoveOthers`/`SV_RestoreMove` skip | Lag-comp rewind path is bypassed |
| `sv_main.cpp:1343,1371` | `pfnUpdateClientData`/`GetWeaponData` | Client receives non-predicted weapon state |
| `sv_main.cpp:5104` | Per-update flag transmission | Weapon flags sent every frame instead of delta'd |
| `pr_cmds.cpp:1311` | Event playback skip | Local event prediction skipped |

**Every gate keys off the SHOOTER's flags, never the target's.** This means cl_lc=0 / cl_lw=0 is a strict self-handicap:

- The shooter must lead targets by their full latency (no rewind to compensate).
- Other players hitting the cl_lc=0 player still get rewound normally — they're a normal target.
- cl_lw=0 additionally disables client-side weapon prediction (animations + reload feel laggy at non-LAN ping).

**No exploit angles found:**
- Aimbot performance: with cl_lc=0, aimbots that track current position must lead, slightly degrading their effectiveness. Not a meaningful protection but also not an exploit angle the player gains.
- Wallhack/ESP: independent of cl_lc/cl_lw.
- Hit-reg manipulation: self-handicap means harder hits, never easier.
- Server CPU exploit: no — skip-rewind is cheaper than rewind, can't be weaponized.
- Info leak: cl_lw=0 receives more detailed weapon data, but only about YOUR OWN weapon. No other-player info exposed.
- KTPAntiCheat detection: searched the AC repo; zero references to cl_lc / cl_lw / lagcomp / weapon-prediction. AC rules don't depend on these values.

**Legitimate niche use case** (the player's likely angle): cl_lc=0 eliminates "shot through wall" / "behind cover and still died" complaints. With lag comp off, you only hit what you currently see, not what the server rewound. CPL/CAL-era CS 1.6 LAN players sometimes preferred this for "cleaner feel."

Documented trade-off in `KTP Cvar List.md`.

### Changed — cl_cmdrate upper bound 500 → 1000

`gs_altvalues[3]` raised from `"500"` to `"1000"`. Range becomes 100-1000.

#### Why

Player wants to test a new hit-reg formula at higher input resolution. Engine and bandwidth math support it:

- **Bandwidth at cl_cmdrate=1000:** ~60 KB/s (60 byte packets × 1000 pps). `rate=100000` = 100 KB/s, comfortable headroom.
- **CMD_MAXBACKUP=64** (sv_user.h:36) — hard cap on commands per packet, server drops client if exceeded. Doesn't directly limit cmdrate.
- **Server CPU:** KTP-ReHLDS already moved lag-comp from per-cmd to per-packet (~90% overhead reduction at high cmd rates per CHANGELOG line 183). 13 active players × 1000 cmd/s × ~10µs pmove ≈ 13% CPU on cmd processing. Fits comfortably on isolated SCHED_FIFO core.
- **Useful range:** `cl_cmdrate ≤ client_fps`. Setting cl_cmdrate above your fps wastes bandwidth (extra packets carry only backups). Most useful at cmdrate = client fps.

#### Trade-offs documented

- ✅ Tighter input timestamping (1ms windows at cmdrate=1000 vs 10ms at cmdrate=100)
- ✅ Faster reaction-time resolution
- ❌ More UDP packets visible on the wire — slightly more susceptible to packet loss in poor-network scenarios
- ❌ Higher server CPU per client (linear)

### Implementation

- `gs_cvars[]` indices 2,3 (cl_lc, cl_lw) removed. Subsequent indices shift down by 2.
- `gs_calvalues[]` matching entries removed.
- `gs_priority_cvars[]` cl_lc, cl_lw entries removed; `PRIORITY_CVARS_COUNT` 9 → 7.
- `HUD_TAKESSHOTS_INDEX` 16 → 14, `M_PITCH_INDEX` 17 → 15 (downstream constants shift).
- `MIN_MAX_CVAR_START` 33 → 31. Range cvars at logically the same positions, just renumbered.
- `TOTAL_CVARS` 40 → 38. `STANDARD_CVARS_COUNT` unchanged (cl_lc/cl_lw weren't in standard rotation).
- `gs_altvalues[3]` (cl_cmdrate upper bound) "500" → "1000".

Documentation: `KTP_Documentation/KTP Cvar List.md` updated — `cl_lc` and `cl_lw` rows removed from Network & Prediction; `cl_cmdrate` range updated to 100-1000; footer date bumped.

---

## [7.24] - 2026-04-28

### Added — Reverted v7.13 over-removal: 7 cvars re-added

A 2026-04-28 audit of the 25 cvars dropped from enforcement in v7.13 (2026-02-17) found 7 that were misclassified as "engine-limited values" or "not policed." They actually register with `pfnRegisterVariable(name, default, 0)` — flag `0` means no `FCVAR_SERVER`, no engine-side clamp. The client can set them to any value, and several have known competitive-anticheat impact.

Re-added cvars (all to standard rotation, exact-match enforcement = GoldSrc default):

| Cvar | Value | Family | Defeats |
|---|---|---|---|
| `cl_pitchspeed` | `225` | Keyboard-look | Alias-based no-recoil (vertical) |
| `cl_yawspeed` | `210` | Keyboard-look | Alias-based no-recoil (horizontal) |
| `cl_anglespeedkey` | `0.67` | Keyboard-look | Speed multiplier amplification |
| `m_side` | `0.8` | Mouse | Side-strafe sensitivity scaling |
| `gl_picmip` | `0` | Visual | Wall-texture-flattening wallhack class |
| `r_glowshellfreq` | `0` | Visual | Glow-shell ESP overlay (CS 1.6 lineage) |
| `r_traceglow` | `0` | Visual | Glow-shell trace-debug ESP companion |

### Why — keyboard-look cvars (alias-based no-recoil scripts)

Standard HL1 community pattern, not theoretical:

```
alias _norec1 "+lookdown; wait; -lookdown; alias norec _norec2"
alias _norec2 "wait; alias norec _norec1"
bind mouse1 "+attack; norec"
```

While `mouse1` is held, the alias loop pulses `+lookdown` every other tick. Each pulse moves the view down by `cl_pitchspeed × frametime` degrees. With `cl_pitchspeed=9999` and 1000fps, a single tick pulse rotates the view ~10° downward — enough to cancel the upward `punchangle` kick of full-auto weapons (BAR, MP44, MG42). Clamped values (`225`/`210`/`0.67`) make the per-tick correction too small to keep up with sustained recoil. `m_side` is added for completeness — same family, freely settable, default 0.8.

### Why — visual cvars (wallhack / ESP defenses)

- **`gl_picmip`** at high values (e.g. 16) reduces wall textures to solid-color blocks. Player models render with their own texture set, producing high-contrast silhouettes against terrain. Documented CS 1.6 wallhack, applies to DoD via shared engine. Modern client builds clamp 0-3 but not all do — defense-in-depth at the server side.
- **`r_glowshellfreq`** + **`r_traceglow`** historically used in CS 1.6 ESP scripts to render entity glow shells through walls. Default `r_glowshellfreq=2.2` and `r_traceglow=0`; we enforce both at 0 to disable the entire glow-shell rendering path that ESPs hooked.

### Why these were missed in v7.13

The v7.13 cleanup framed the keyboard-look trio as "engine-limited" alongside actually-clamped cvars (`cl_upspeed`, `cl_movespeedkey` — those have FCVAR_SERVER OR are clamped server-side via `sv_maxspeed`). The visual trio (`gl_picmip` / `r_glowshellfreq` / `r_traceglow`) was framed as "settings we don't police" — that was a classification mistake, not a defensible decision. ~~Mouse-aim cvars (`m_pitch`, `sensitivity`, `m_yaw`) were properly enforced~~ — **CORRECTED 2026-08-11: only `m_pitch` was ever enforced.** `sensitivity` and `m_yaw` appear nowhere in `gs_cvars[]`, were never in the v7.13 removal list, and no entry in this changelog ever adds or removes them — so far as the record shows they were never enforced at all. The keyboard-look companions and visual exploit cvars slipped through. 🔻 **This sentence had a real cost and is why it is struck rather than rewritten.** It is the belief that let the 2026-04-28 audit of the v7.13 removals stop at the 25 removed cvars without asking whether the mouse-aim family outside that set was covered — a false claim about coverage reading as coverage. Extending enforcement to those two is a separate decision (blind-audit item 5.4) and is NOT implied by this correction. Surfaced 2026-04-27 in CrankinHawg-suspicion analysis; live as anti-cheat regression for ~2.5 months.

### Other v7.13-removed cvars audited and confirmed safe to leave out (18)

`gl_affinemodels`, `gl_alphamin`, `gl_cull`, `gl_dither`, `gl_keeptjunctions`, `gl_lightholes`, `gl_palette_tex`, `gl_round_down` (8 visual nothings), `cl_fixtimerate`, `cl_gaitestimation` (self-harm only), `cl_upspeed`, `cl_movespeedkey` (server-side `sv_maxspeed`/consistency clamps cover these), `ambient_fade`, `ambient_level` (atmospheric audio), `lookspring`, `lookstrafe` (legacy mouselook settings), `r_bmodelinterp` (door interpolation), `r_wadtextures` (texture loading flag). Either no exploit surface, fully covered by server-side clamps, or already engine-clamped.

### Implementation

- Inserted into `gs_cvars[]` at indices 25-31, between `s_show` and `texgamma` (preserves `HUD_TAKESSHOTS_INDEX=16` and `M_PITCH_INDEX=17`).
- `MIN_MAX_CVAR_START` shifted `26 → 33`. Range cvars (`lightgamma`, `cl_bob`, `cl_updaterate`, etc.) keep their original ordering, just renumbered.
- `TOTAL_CVARS` `33 → 40`. `STANDARD_CVARS_COUNT` `24 → 31`.
- Standard rotation (1.0s/cvar), so each cvar is checked every ~31s. These are static cvars — an attacker can't pulse them between shots faster than the rotation catches them.

---

## [7.23] - 2026-04-25

### Added
- **Adopted `ktp_version_reporter` shared include** — plugin now registers with the fleet-wide `amx_ktp_versions` rcon command (ADMIN_RCON). Output reports name, version, build SHA, and build time alongside other KTP plugins. See KTPMatchHandler 0.10.116 for the canary release introducing the include.
- **`compile.sh` build-info generation** — git short SHA + UTC build time written to `build_info.inc` and baked into the .amxx so the rcon command can report what's actually deployed.

### Changed
- **Standardized version constants** — `gs_PLUGIN`/`gs_VERSION`/`gs_AUTHOR` `new const[]` array declarations replaced with `PLUGIN_NAME`/`PLUGIN_VERSION`/`PLUGIN_AUTHOR` `#define`s (matching every other KTP plugin's convention). All call sites updated; `gs_year` retained since it's a separate concept. No behavioral change.

### Fixed
- **`compile.sh` temp-dir nesting bug** — `cp -r src dst` accumulates nested `include/` dirs on re-runs when `dst` already exists. Pre-existing files survived from the first-ever run; new shared includes added later landed at `/tmp/ktpbuild/include/include/...` and were invisible to amxxpc. Added `rm -rf "$TEMP_BUILD"` before `mkdir`. Discovered while wiring `ktp_version_reporter`.

## [7.22] - 2026-03-24

### Enforcement Range Adjustments

**Changed:**
- **`rate` locked to exact 100000** — Was enforced as a range (100000-1000000). Now only `rate 100000` is accepted. Players with higher or lower rate values are auto-corrected.
- **`cl_updaterate` max lowered from 200 to 120** — Matches `sv_maxupdaterate 120` on all servers. Client.dll clamps to 102 anyway, so the effective ceiling is unchanged.
- **`ex_interp` range adjusted to 0.01-0.05** — Floor raised from 0 to 0.01 (1 update frame minimum buffer, prevents teleporting on any jitter). Max raised from 0.03 to 0.05 (accommodates SA/EU players with 140-160ms ping).

**Removed:**
- **`cl_smoothtime` enforcement removed** — Purely cosmetic cvar controlling own-character position smoothing. No competitive advantage; removing enforcement lets players choose their own smoothing preference (recommended 0.05 or 0 in Discord guide).
- **`lightgamma` floor adjusted from 1.81 to 1.809** — IEEE 754 float precision: `1.81` is stored as `1.80999994` and reported back as `1.809` by the engine. The old floor flagged correctly-set players as violations. `1.809` matches the engine's actual representation while still protecting against the <1.81 crash threshold.

---

## [7.21] - 2026-03-24

### Performance Optimizations

**Changed:**
- **Cvar name → index lookup via Trie** — `client_cvar_changed` and `fn_querycvar` used a 34-entry `equal()` linear scan on every callback (~43 callbacks/sec/player at steady state). Replaced with a `TrieGetCell` hash lookup — O(1) instead of O(n). Single highest-impact optimization.
- **m_pitch check uses integer index compare** — `fn_checkvalues` compared `equal(s_CVARNAME, gs_pitch)` (string walk) on every exact-cvar validation. Now compares `cvar_index == M_PITCH_INDEX` (single instruction).
- **hud_takesshots check uses integer index compare** — Same pattern in `fn_enforce_cvar`. `equal(s_CVARNAME, "hud_takesshots")` → `cvar_index == HUD_TAKESSHOTS_INDEX`.
- **Disconnect enforcement reset uses dirty flag** — The 34-iteration `gi_enforce_attempts`/`gb_filterstuff_warned` reset loop in `client_disconnected` now only runs if `gb_hasViolations[id]` is true. Most disconnecting players have zero violations, making the common case O(1).
- **Removed per-player `log_amx` on monitoring start** — Eliminated 24 `log_amx` disk writes per match connect wave (one per player × 24 players).

---

## [7.20] - 2026-03-13

### Discord Task Leak Fix + Cleanup

**Fixed:**
- **Discord task leak caused doubled notifications on player interleave** — `set_task(DISCORD_DELAY, "send_discord_violations")` used no task ID, so switching players created orphaned timer tasks that fired independently, sending duplicate Discord embeds. Now uses per-player task IDs (`id + TASK_DISCORD_SEND`) with proper `remove_task` on player switch and disconnect.
- **`task_deferred_enforce` accessed `g_deferPending` with invalid index on bounds-check failure** — Error path cleared bitmask arrays using the same `id` that just failed the `id < 1 || id > MAX_PLAYERS` bounds check, risking out-of-bounds array access. Now returns immediately without array access.
- **Chat/Discord announcements showed rate cvars with unnecessary decimals** — Network cvars (rate, cl_cmdrate, cl_updaterate) displayed as `100000.000` instead of `100000`. Now uses integer format for values >= 100, matching the enforcement path.
- **Stale comment on standard cvar rotation** — Comment said "every 10 seconds" but actual interval is 1.0s per `STANDARD_CHECK_INTERVAL`.

**Changed:**
- `fn_enforce_cvar` from `public` to `stock` — only called internally, never by the engine.

**Removed:**
- Unused `s_CALVALUE` parameter from `fn_enforce_cvar` — was passed through but never read inside the function.
- Dead `g_deferToAlt` array — only existed to reconstruct the removed `s_CALVALUE` parameter.

---

## [7.19] - 2026-03-12

### Deferred Enforcement Queue + Cleanup

**Fixed:**
- **Multiple simultaneous cvar violations dropped — only last enforced** — `defer_enforcement` used a single-slot per player: `remove_task` + `set_task(0.0)` overwrote the deferred data for each new violation, so only the last one was enforced. During initial 34-cvar scan or when multiple violations arrived in the same frame, earlier violations were silently lost. Replaced with per-cvar bitmask queue (`g_deferPending` + `g_deferPendingHi`) that accumulates all pending violations and processes them all in `task_deferred_enforce`.
- **`gi_cvarnum` global loop variable could be clobbered** — Used as the loop variable in `client_cvar_changed`, but being a global meant any reentrant or interleaved call path could clobber it. Replaced with a local `ci` variable.
- **`fn_loopquery` missing bot/HLTV guard** — If a bot or HLTV index somehow reached `fn_loopquery`, `query_client_cvar` would be called against a non-real client. Added `is_user_bot()` and `is_user_hltv()` checks.
- **`fn_msginitial` missing bounds check** — No `id < 1 || id > MAX_PLAYERS` guard, unlike all other task handlers. Added for consistency.
- **Hardcoded m_pitch values not using constants** — Enforcement path used `"-0.022"` and `"0.022"` string literals instead of `inverse_p` and `gs_calvalues[17]`. Now uses the defined constants.
- **Stale comments on monitoring intervals** — Function comments said "every 2 seconds" and "every 10 seconds" but actual intervals are 0.5s and 1.0s respectively. Fixed to match `PRIORITY_CHECK_INTERVAL` and `STANDARD_CHECK_INTERVAL` defines.
- **Discord description buffer too small** — 1024-byte buffer could truncate when 32 violations are buffered (~85 chars each). Increased to 2048 bytes.
- **`ktp_discord.inc` embed description truncated to 383 chars** — `escapedDesc[384]` local buffer in `ktp_discord_send_embed_audit` silently truncated descriptions beyond 383 chars. Now uses global `g_ktpDiscordEscapedBuf[2200]`. Payload buffer increased to 3072. (ktp_discord.inc v1.3.4)
- **Removed dead `QUERIES_PER_TICK` define** — Unused leftover from pre-rotation design.
- **`gs_altvalues` index guard in `task_deferred_enforce`** — Added `idx >= MIN_MAX_CVAR_START` check before accessing `gs_altvalues[idx - MIN_MAX_CVAR_START]` to prevent negative index if `g_deferToAlt` is unexpectedly true for an exact cvar.
- **Hardcoded m_pitch index 17 → `M_PITCH_INDEX` constant** — Explicit define prevents silent breakage if cvar array is reordered.

**Also recompiled:** KTPMatchHandler, KTPAdminAudit, KTPFileChecker, KTPHLTVRecorder (pick up ktp_discord.inc v1.3.4 buffer increase).

---

## [7.18] - 2026-03-12

### Enforcement Accuracy Fixes

**Fixed:**
- **Rate limiter dropped legitimate cvar events** — The 1-second per-player gate in `client_cvar_changed` silently swallowed real cvar change events if multiple cvars changed within the same second. Removed — deferred enforcement already prevents frame freezes, making the rate limit unnecessary and harmful.
- **Enforcement flag suppressed ALL cvar events** — `gb_enforcing_cvar` was a simple boolean that blocked the next `client_cvar_changed` callback regardless of which cvar it was for. If the enforcement response for cvar A arrived and a real change to cvar B happened in the same window, B was silently dropped. Changed to store the enforced cvar name and only skip events matching that specific cvar.
- **Uncached `get_cvar_num("ktp_match_competitive")` on every enforcement** — Called on every `fn_enforce_cvar` invocation for `hud_takesshots` checks. Now cached via `get_cvar_pointer` at init with lazy re-cache if KTPMatchHandler loads after CvarChecker.
- **Dead store in `fn_msginitial`** — `get_user_name()` result stored to `gs_logname` but never used in the function. Removed.
- **`bool:` tag mismatch on `equal()` return** — `new bool:is_pitch = equal(...)` caused compiler warning 213 since `equal()` returns untagged cell. Changed to untagged `new is_pitch`.

---

## [7.17] - 2026-02-25

### Range Cvar Correction Fix + Buffer Safety

**Fixed:**
- Range cvars (lightgamma, cl_updaterate, cl_cmdrate, rate, ex_interp, fps_max, etc.) always corrected to **minimum** even when player's value exceeded the **maximum**. Now correctly corrects to the nearest bound.
- Hardcoded buffer sizes in `get_configsdir()` (32 instead of 63) and `formatex()` (57 instead of 127) replaced with `charsmax()` to use actual buffer capacity
- Header comment version/date now matches `#define VERSION`

---

## [7.16] - 2026-02-20

### Index Out of Bounds Fix

**Fixed:**
- Runtime error 4 (index out of bounds) in `fn_loopquery` / `fn_query_parallel` when player ID equals `MAX_PLAYERS`

**Changed:**
- All player arrays from `[MAX_PLAYERS]` to `[MAX_PLAYERS + 1]` (off-by-one safety)

**Added:**
- Bounds checks (`id < 1 || id > MAX_PLAYERS`) on all functions receiving player ID parameter

---

## [7.15] - 2026-02-19

### Performance Fix: Deferred Enforcement

**Fixed:**
- `clc_cvarvalue2` opcode processing taking 160-185ms (froze entire server frame) — enforcement logic (`get_user_*`, `log_amx`, `client_print` broadcast) was running inside the opcode handler

**Changed:**
- Enforcement now deferred to next frame via `set_task(0.0)` — opcode handler returns immediately
- Monitoring tasks use offset task IDs (`id + 1000`, `id + 2000`) to avoid collisions
- One query per tick per rotation (engine only processes ~1 cvar callback per frame)
- Priority rotation: 1 cvar every 0.5s (full cycle: 4.5s for 9 cvars)
- Standard rotation: 1 cvar every 1.0s (full cycle: 25s for 25 cvars)

**Removed:**
- Debug `log_amx` calls in `fn_querycvar`, `fn_firstcomplete`, `fn_start_monitoring`

---

## [7.14] - 2026-02-18

### fps_max Range Update

**Changed:**
- `fps_max` max raised from 500 to 750

---

## [7.13] - 2026-02-17

### Cvar List Cleanup

**Removed:**
- 25 unnecessary cvars: rendering tweaks (`gl_affinemodels`, `gl_alphamin`, `gl_cull`, `gl_dither`, `gl_keeptjunctions`, `gl_lightholes`, `gl_palette_tex`, `gl_picmip`, `gl_round_down`), engine-limited values (`cl_fixtimerate`, `cl_gaitestimation`, `cl_upspeed`, `cl_anglespeedkey`, `cl_movespeedkey`, `cl_yawspeed`, `cl_pitchspeed`, `ambient_fade`, `ambient_level`), and settings we don't police (`lookspring`, `lookstrafe`, `m_side`, `r_bmodelinterp`, `r_glowshellfreq`, `r_traceglow`, `r_wadtextures`)
- Total enforced cvars reduced from 59 to 34 (26 exact + 8 range)

**Changed:**
- Priority cvar list updated: replaced `cl_yawspeed`, `cl_pitchspeed`, `lightgamma`, `cl_bob` with `cl_pitchdown`, `cl_pitchup`, `cl_lc`, `cl_lw`
- `cl_updaterate` max raised from 120 to 200 (matches `sv_maxupdaterate`)
- Startup message now uses `TOTAL_CVARS` constant instead of hardcoded count

---

## [7.12] - 2026-02-04

### Dynamic hud_takesshots Enforcement

**Changed:**
- `hud_takesshots` enforcement now only applies to competitive matches (`.ktp`, `.ktpOT`)
- Non-competitive modes (`.12man`, `.scrim`, `.draft`) no longer require `hud_takesshots 1`
- Uses `ktp_match_competitive` cvar from KTPMatchHandler to determine match type

---

## [7.11] - 2026-01-20

### Discord Notification Grouping

**Changed:**
- Group all cvar violations into single Discord embed per player (reduces spam)
- `ktp_cvar_discord` now defaults to 1 (enabled)

**Added:**
- Track repeat violations with count per cvar in grouped notification
- 5-second timed window before sending grouped notification

---

## [7.10] - 2026-01-13

### Discord Branding

**Changed:**
- Discord embed title now includes `:ktp:` emoji for consistent branding

---

## [7.9] - 2026-01-09

### Discord Toggle

**Added:**
- `ktp_cvar_discord` cvar (0/1) to disable Discord logging for cvar checker
- Default: 0 (disabled) to reduce Discord webhook spam
- Separate from global discord.ini - allows disabling cvar spam specifically

**Changed:**
- Startup message now shows Discord status

---

## [7.8] - 2025-12-31

### Debug Log Cleanup

**Removed:**
- `fn_msginitial()` debug logging (no longer needed)

---

## [7.7] - 2025-12-21

### Shared Discord Config

**Changed:**
- Now uses `ktp_discord.inc` for Discord integration
- Config now loaded from `discord.ini` (same as other KTP plugins)

**Removed:**
- `fcos_discord_enabled` cvar (replaced by shared config)
- `fcos_discord_webhook` cvar (replaced by shared config)
- Direct webhook code (replaced with relay pattern)

---

## [7.6] - 2025-12-20

### cl_filterstuffcmd Detection and Warning System

**Added:**
- Enforcement attempt tracking per player per cvar
- After 3 failed enforcement attempts, shows detailed warning message
- Warning explains `cl_filterstuffcmd` must be 0 and how to fix
- Announcement to all players when enforcement is blocked

**Changed:**
- Stops spamming chat after warning is shown once per cvar
- Resets tracking when player fixes the cvar value

---

## [7.5] - 2025-12-08

### Timing Fixes and Debug Improvements

**Fixed:**
- `fn_servermessage()` timing - Moved from `plugin_init()` to `plugin_cfg()` for proper execution order

**Added:**
- Debug logging in `fn_msginitial()` for troubleshooting
- Safety check with `is_user_connected()` before client prints

**Changed:**
- Initial check message now uses `print_chat` instead of `print_console` for better visibility
- Updated "KTPAMXX" branding to "KTP AMX" for consistent naming

---

## [7.4] - 2025-12-02

### Priority-Based Periodic Monitoring

**Added:**
- Periodic cvar query system - Actively queries cvars to trigger ReHLDS callback
- Priority cvar system - 9 critical cvars (m_pitch, cl_yawspeed, cl_pitchspeed, lightgamma, cl_bob, cl_updaterate, cl_cmdrate, rate, ex_interp) checked every 2 seconds
- Standard cvar rotation - 50 cvars rotated every 10 seconds (5 per check)

**Performance:**
- ~5 queries/sec per player (~160 q/s for 32 players)
- ~0.4% CPU usage
- ~8 KB/s network overhead
- Priority cvars detected in <2s, standard cvars in <100s (worst case)

**Clarified:**
- System is query-based, not truly "real-time" - Server must actively query cvars

---

## [7.3] - 2025-11-29

### Bug Fixes and Chat Announcements

**Fixed:**
- Cvar callback async bug - Now looks up cvar by name instead of relying on counter

**Added:**
- Chat announcements - All players see when a cvar is corrected

---

## [7.2] - 2025-11-28

### Cvar List Updates

**Added:**
- `gl_round_down` (value: 3)
- `hud_takesshots` (value: 1)

**Fixed:**
- `lightgamma` min changed from 1.7 to 1.81
- `ex_interp` max changed from 0.04 to 0.03

**Stats:**
- Total cvars: 59 (51 exact + 8 ranges)

---

## [7.1] - 2025-11-28

### Pure Enforcement + Discord

**Added:**
- `/cvar` command - Manual cvar check for all players
- Discord webhook logging - Optional real-time violation alerts via cURL
- `fcos_discord_enabled` cvar - Enable/disable Discord logging
- `fcos_discord_webhook` cvar - Discord webhook URL

**Removed:**
- All punishment cvars (warnings, name change, slay, kick, ban)
- All punishment logic - Pure enforcement only

**Stats:**
- Simplified to 443 lines (down from 1047 lines in v6.5)

---

## [7.0] - 2025-11-28

### MAJOR UPGRADE: Real-time Detection with KTPAMXX

**Added:**
- `client_cvar_changed()` forward - Real-time detection for ALL cvars via KTPAMXX

**Performance:**
- 100% real-time detection - No periodic polling overhead
- Instant detection - < 1 second response time for all cvars

**Requirements Changed:**
- Now requires KTPAMXX (Modified AMX Mod X with pfnClientCvarChanged callback)
- Now requires KTP-ReHLDS (Custom ReHLDS with client cvar callback support)

**Removed:**
- Backwards compatibility (no ReAPI support, no periodic polling)
- Kick/ban system - Enforcement only (no punishments)
- MOTD warnings - Console logging only
- Priority tier system - Not needed with real-time detection

---

## [6.5] and Earlier

See git history for older versions featuring:
- Backwards compatibility with standard AMX Mod X
- ReAPI support for cvar querying
- Punishment systems (warnings, kicks, bans)
- MOTD warning displays
- Priority tier detection system

---

## Credits

**Current Maintainer:**
- **Nein_** ([@afraznein](https://github.com/afraznein)) - KTPAMXX integration, pure enforcement redesign, Discord webhooks

**Original Author:**
- **SubStream** - Force CAL Open Settings (fcos)
- Original Thread: http://forums.alliedmods.net/showthread.php?t=25927
