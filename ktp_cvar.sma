/*
 *   Title:    KTP Cvar Settings (fcos)
 *   Author:   Nein_
 *
 *   Current Version:   7.53
 *   Release Date:      2026-12-28
 *
 *   Changelog:
 *   7.53 2026-12-28 - Player names are markdown-escaped in Discord embeds. The chat line with the
 *                     plugin name and version, sent to each player 5 s after joining, is gone.
 *   7.52 2026-12-27 - Exact rules compare exactly. An answer that is not a plain decimal is logged as the
 *                     client sent it, and chat and the embed show that text for it and for every
 *                     exact rule. The startup line names the author again.
 *   7.51 2026-12-06 - ktp_net_label after the go-live flush and each closing flush, so a drop in the
 *                     first 10 s of a half is not filed as prelive, nor one just after it under the half.
 *   7.50 2026-12-05 - ktp_match_end flushes the net slice only while a half is live, as ktp_match_aborted
 *                     does; a match finalized on the next map no longer files the level change under
 *                     the dead half. Both gate on a live-half flag, not on the flush task existing.
 *   7.49 2026-12-05 - A net cvar value of 12+ characters no longer logs a NETOBS_SNAPSHOT "change"
 *                     on every poll. Snapshot lines written at halftime carry half=0, not half=1.
 *   7.48 2026-12-05 - Client values must be a plain decimal of at most 32 characters before they
 *                     are judged; anything else is a violation. A 60+ character value read as 0.0
 *                     and "nan" matched every exact value, so both passed the rules.
 *   7.47 2026-12-02 - ktp_match_aborted closes the net-slice flush (it ran on under the dead match id
 *                     after .forcereset / 2nd-half .cancel / abandon). Forwards come from
 *                     ktp_matchhandler.inc. hud_takesshots re-queried for everyone at go-live.
 *                     Dead own-correction echo guard removed.
 *   7.46 2026-11-04 - cl_upspeed added to the observe-only set: the DoD client registers it, 7.13
 *                     dropped it, and no value has been ruled since. Logged, never enforced.
 *   7.45 2026-10-24 - net slice flush every 10 s (was 60): one slice per server net: window and about
 *                     one respawn wave, so a chat complaint points at the slice it follows.
 *   7.44 2026-10-24 - ktp_net_flush every 60 s while a half is live, so the engine's per-client net
 *                     slice comes in minutes, not halves; chat complaints can be read against the minute.
 *   7.43 2026-10-19 - NETOBS_SNAPSHOT: the five net cvars the rotation already polls, logged per player
 *                     when first complete, on change, and at match start / half end / match end with the
 *                     match id; closes the engine's per-client net slice (ktp_net_flush) at those boundaries.
 *   7.42 2026-09-18 - FIXED: ex_interp below the floor is corrected and
 *                      continues -- it no longer escalates to BLOCKED, so it
 *                      cannot refuse .ready. 0.009 was the floor itself until
 *                      7.38, so a long-legal value silently became a match
 *                      stopper once KTPMatchHandler 7.41 read the blocked
 *                      state. The floor stays 0.01 and the correction still
 *                      goes out; only the escalation is dropped, and only for
 *                      this cvar below its floor. Every other cvar, and
 *                      ex_interp above its ceiling, still blocks.
 *                    * ADDED: INTERP_UNCORRECTED log line, once per streak,
 *                      where FILTERSTUFF_BLOCKED used to be written for it
 *   7.41 2026-09-13 - ADDED: ktp_cvar_get_blocked native + "ktp_cvar_checker"
 *                      library, so KTPMatchHandler can refuse .ready while a
 *                      player is blocking an enforced correction. Blocked
 *                      holds from the BLOCKED branch until the cvar answers in
 *                      range or the player disconnects.
 *                    * CHANGED: a map change (client_disconnected drop=false)
 *                      carries blocked cvars to the same authid, so halftime
 *                      does not reopen .ready while they are re-detected
 *                    * CHANGED: hud_takesshots' competitive-only gate moved to
 *                      fn_takesshots_exempt(), shared by enforcement and the
 *                      native so they cannot disagree
 *                    * CHANGED: BLOCKED chat/console text says the match
 *                      plugin refuses .ready instead of "unable to participate"
 *   7.40 2026-09-12 - Removed fastsprites, gl_nobind, gl_nocolors, gl_playermip
 *                      and r_luminance. The DoD client does not register them:
 *                      it answers "Bad CVAR request", which parses to 0.0 and
 *                      matched the enforced 0, so these passed on every client
 *                      and enforced nothing.
 *                    * FIXED: BLOCKED chat, console and FILTERSTUFF_BLOCKED log
 *                      lines render the player's value with %.6f (was %.2f /
 *                      %.3f, so 0.008999 logged as 0.00)
 *   7.39 2026-09-09 - cl_bob ceiling 0.011 -> 0.01 (operator ruling).
 *   7.38 2026-09-08 - Enforcement write-back sends the bound's own table string.
 *                      AMXX's %f truncates instead of rounding, so a bound whose
 *                      float32 sits just under its decimal value went out one
 *                      digit short (0.01 -> "0.009", 0.009 -> "0.008"), the
 *                      client re-reported it, it failed the same bound, and after
 *                      MAX_ENFORCE_ATTEMPTS the player was announced as blocking
 *                      enforcement. On the x87 core it also hit exact values
 *                      (0.5 -> "0.499", 89 -> "88.999").
 *                    * FIXED: client_cmd sends gs_calvalues[]/gs_altvalues[]/
 *                      inverse_p verbatim -- identical strings parse to identical
 *                      floats, so the compare is exact with no tolerance
 *                    * FIXED: defer queue carries WHICH bound was crossed (bit
 *                      per range cvar), not a float copy of it
 *                    * FIXED: BLOCKED instructions, chat, log and Discord text
 *                      show the same string -- "m_pitch 0.021" was being typed
 *                      by players who followed the console instruction
 *                    * ADDED: tools/check_enforce_roundtrip.py (CI) runs every
 *                      bound through the write-back on both FPU models
 *                    * CHANGED: ex_interp floor 0.009 -> 0.01, the value the
 *                      public cvar list tells players to set. 0.009 was the
 *                      7.22 nudge around this exact defect and never worked
 *                      (it truncated to "0.008"); with the string write-back
 *                      the intended value round-trips. One packet at
 *                      cl_updaterate's floor, held by check_interp_pairing.py
 *                    * REMOVED: cl_nopred / cl_nodelta observe-only queries --
 *                      the DoD client answers "Bad CVAR request" to both, on
 *                      every query ever sent (4,446 of 4,446 in the fleet logs)
 *   7.37 2026-08-30 - ex_interp pairing check compares against the EFFECTIVE
 *                      packet interval, not the requested one. The engine
 *                      floors a sub-10 cl_updaterate to 0.1s, then clamps into
 *                      [1/sv_maxupdaterate, 1/sv_minupdaterate]; inside the
 *                      enforced 100-120 band requested and effective coincide,
 *                      so the headline case was right and the case the check
 *                      most wants -- an UNCORRECTED client -- was missed.
 *                    * FIXED: need = engine-effective interval (was 1/updaterate)
 *                    * FIXED: low-updaterate clients no longer false-positive --
 *                      sv_minupdaterate is 90 fleet-wide, so a 0.05s request is
 *                      actually served at 1/90 and was being judged against 0.05
 *                    * FIXED: INTERP_EPSILON 1e-4 -> 1e-6, closing a sub-0.1ms
 *                      blind band (float error is ~1e-9 at these magnitudes)
 *                    * FIXED: fn_netobs_query_observed missing bot/HLTV guard
 *   7.36 2026-08-30 - client_infochanged now makes ZERO userinfo reads. Core
 *                      executes the forward while holding a pointer to the
 *                      player's name inside KTP-ReHLDS's 4-slot rotating
 *                      info-value buffer, then caches from that pointer after
 *                      the forward returns; every found get_user_info() in
 *                      between advances the rotation, and once enough plugins
 *                      read (admin.sma's name read plus this plugin's four as
 *                      of 7.35) the name slot is recycled — players' cached
 *                      names became their own rate ("100000"). The forward now
 *                      only marks the slot dirty; the priority rotation task
 *                      consumes the flag and samples userinfo outside the
 *                      forward, within one 0.3s tick. KTPAMXX#84 (core copies
 *                      the name before the forward) is the permanent close for
 *                      the class; 7.36 keeps this plugin out of the shared
 *                      read budget on pre-#84 cores and stays as
 *                      defence-in-depth after the core waves.
 *   7.35 2026-08-29 - Add the ex_interp/cl_updaterate pairing check on the
 *                      QUERY path (ex_interp is already monitored and already
 *                      priority, so this costs no new queries -- 7.34 reached
 *                      for userinfo, where the key does not exist). Transitions
 *                      only. Adds cl_nopred/cl_cmdbackup/cl_nodelta as
 *                      observe-only, held outside gs_cvars so they are never
 *                      enforced.
 *   7.34 2026-08-29 - Observe rate/cl_updaterate from userinfo (log-only,
 *                      nothing new enforced). These two are not incidental
 *                      settings: the engine assigns rate to cl->netchan.rate and
 *                      cl_updaterate to cl->next_messageinterval, so they ARE the
 *                      client's bandwidth cap and packet cadence. Zero added
 *                      queries -- same userinfo path 7.33 uses for cl_lc/cl_lw,
 *                      and a mid-session edit logs immediately instead of waiting
 *                      up to a full rotation cycle.
 *                      NOTE: ex_interp is NOT a transmitted userinfo field, so it
 *                      cannot be read this way; a paired interp check needs the
 *                      query path and is deliberately left out of this version.
 *   7.33 2026-08-26 - Observe cl_lc/cl_lw (log-only — the v7.25 enforcement removal
 *                      stands). SV_SetupMove skips lag compensation entirely when
 *                      either flag is 0, and an ABSENT userinfo key parses as 0, so
 *                      an affected player leads by their full ping without ever
 *                      touching a cvar. Read from userinfo at monitoring start and
 *                      on client_infochanged transitions; a 1/1 player (the normal
 *                      case) writes no log line. Events: LAGCOMP_OFF,
 *                      LAGCOMP_CHANGED, LAGCOMP_SAMPLER_OK (once per map load).
 *   7.32 2026-08-09 - Standard cvar tier is DERIVED at init (gs_cvars minus
 *                      gs_priority_cvars) instead of a hand-typed 22-entry array that
 *                      every add/remove/retier had to be replayed into, unchecked. A
 *                      cvar dropped from the typed list would have been enforced by
 *                      neither tier. Init also logs CVAR TIER MISMATCH when a priority
 *                      name matches nothing in gs_cvars -- that cvar is silently
 *                      demoted to the slow tier and a priority slot is wasted.
 *   7.31 2026-07-18 - Discord violation buffer is now PER-PLAYER (was a single global buffer).
 *                      Two players violating in the same 5s batch window evicted and fragmented
 *                      each other's embed — the common case at match start, not an edge case.
 *                      Buffers are MAX_PLAYERS-sized parallel arrays keyed on slot with authid
 *                      re-verification for slot reuse. Also refreshes the buffered name/IP on
 *                      every violation (was only when the batch opened), so a mid-window rename
 *                      no longer shows a stale name in the embed.
 *   7.30 2026-07-11 - Removed cl_mousegrab from enforcement (client-only SDL pointer-grab
 *                      cvar, no server/aim surface; MOSS rationale obsolete; enforcing 1
 *                      pushed windowed players toward capture-blind exclusive-fullscreen GL).
 *                      TOTAL_CVARS 38->37, standard 23->22, HUD/M_PITCH indices shifted -1.
 *   7.29 2026-07-08 - Per-tier silence tripwire (closes the selective-tier-blocking residual)
 *                    + ADDED: per-tier unanswered counters — a client answering only one
 *                      rotation tier trips event=CVAR_TIER_SILENT + Discord alert after
 *                      ~90s of that tier's silence (ktp_cvar_silent_tier_secs, 0=off;
 *                      30-query floor; suppressed while globally silent so the
 *                      "selective" claim is structurally true). Alert-only, no kick.
 *                      Recovery from total silence resets both tiers (no false accusation).
 *   7.28 2026-07-08 - Silent-client tripwire + hygiene (2026-07-06 assessment CV items)
 *                    + ADDED: per-player unanswered-query liveness counter — a client that
 *                      never answers cvar queries now trips an audit log line
 *                      (event=CVAR_QUERY_SILENT) + Discord alert. Alert-only, no kick.
 *                      Cvars: ktp_cvar_silent_queries (300, 0=off), ktp_cvar_silent_grace (60.0)
 *                    * FIXED: putinserver now clears enforcement/defer/liveness state itself
 *                      (was relying on the previous occupant's disconnect having run)
 *                    * FIXED: steady-state responses were validated twice (query callback +
 *                      client_cvar_changed forward fire back-to-back for the same message) —
 *                      forward now skips responses fn_querycvar already handled
 *   7.27 2026-07-06 - Detection-latency + batching fixes (2026-07-05 review #15 + P2)
 *                    * CHANGED: 8 visual-cheat cvars promoted to the priority tier
 *                      (r_fullbright, r_lightmap, r_luminance, gl_monolights, gl_nocolors,
 *                       gl_overbright, gl_picmip, r_drawentities) — the 31s standard cycle
 *                      left room for scripted toggle-peek-revert
 *                    * CHANGED: priority interval 0.5s → 0.3s (netcode cycle ~4.5s, visual 31s → 4.5s)
 *                    * FIXED: ~7.5s zero-enforcement window per (re)connect — initial sweep
 *                      starts at 1.0s and queries priority cvars first (g_queryOrder)
 *                    * FIXED: /cvar re-entrancy — spam stacked concurrent query chains on one counter
 *                    * FIXED: Discord batch keyed on SteamID, not slot (slot reuse inside the
 *                      5s window misattributed violations; FileChecker 2.6 pattern)
 *   7.26 2026-04-29 - r_glowshellfreq enforced 0 → 2.2 (actual DoD default; kept as integrity
 *                      check, removed false-positive friction — see array comment)
 *   7.25 2026-04-28 - Removed cl_lc/cl_lw from enforcement (engine-source audit: no exploit
 *                      surface); cl_cmdrate cap raised to 1000 for input-resolution testing
 *   7.24 2026-04-28 - Re-added 7 cvars dropped in v7.13 (keyboard-look + visual-exploit
 *                      defenses: cl_pitchspeed/yawspeed/anglespeedkey/m_side + gl_picmip/
 *                      r_glowshellfreq/r_traceglow)
 *   7.23 2026-04-25 - Adopted ktp_version_reporter shared include; standardized version constants
 *   7.22 2026-03-24 - Enforcement range adjustments
 *                    * CHANGED: rate locked to exact 100000 (was range 100000-1000000)
 *                    * CHANGED: cl_updaterate max lowered from 200 to 120 (matches sv_maxupdaterate)
 *                    * CHANGED: ex_interp range adjusted to 0.01-0.05 (was 0-0.03)
 *                    - REMOVED: cl_smoothtime enforcement (purely cosmetic, no competitive advantage)
 *                    - REMOVED: Dead gs_pitch constant (replaced by integer index in v7.21)
 *   7.21 2026-03-24 - Performance optimizations
 *                    * CHANGED: Cvar name lookup via Trie O(1) hash (was O(n) 34-entry linear scan)
 *                    * CHANGED: m_pitch/hud_takesshots checks use integer index compare (was string compare)
 *                    * CHANGED: Disconnect enforcement reset uses dirty flag (skips 34-iteration loop for clean players)
 *                    * REMOVED: Per-player log_amx on monitoring start (24 disk writes per match connect wave)
 *   7.20 2026-03-13 - Discord task leak fix + cleanup
 *                    * FIXED: Discord task leak caused doubled notifications on player interleave
 *                    * FIXED: task_deferred_enforce accessed g_deferPending with invalid index on bounds-check failure
 *                    * FIXED: Chat/Discord announcements showed rate cvars with unnecessary decimals (100000.00 → 100000)
 *                    * FIXED: Stale comment on standard cvar rotation interval
 *                    * CHANGED: fn_enforce_cvar from public to stock (internal-only function)
 *                    * REMOVED: Unused s_CALVALUE parameter from fn_enforce_cvar
 *                    * REMOVED: Dead g_deferToAlt array (no longer needed after s_CALVALUE removal)
 *   7.19 2026-03-12 - Deferred enforcement queue + cleanup
 *                    * FIXED: Multiple simultaneous cvar violations dropped — only last enforced
 *                    * FIXED: gi_cvarnum global loop variable could be clobbered across calls
 *                    * FIXED: fn_loopquery missing bot/HLTV guard
 *                    * FIXED: fn_msginitial missing bounds check
 *                    * FIXED: Hardcoded m_pitch values not using constants
 *                    * FIXED: Stale comments on monitoring intervals
 *                    * FIXED: Discord description buffer too small for 32 violations
 *   7.18 2026-03-12 - Enforcement accuracy fixes
 *                    * FIXED: Rate limiter dropped legitimate cvar events within 1-second window
 *                    * FIXED: Enforcement flag suppressed ALL cvar events, not just the enforced cvar
 *                    * FIXED: Uncached get_cvar_num("ktp_match_competitive") on every enforcement
 *                    * FIXED: Dead store in fn_msginitial (get_user_name result unused)
 *   7.17 2026-02-25 - Range cvar correction fix + buffer safety
 *                    * FIXED: Range cvars always corrected to minimum even when value exceeds maximum
 *                    * FIXED: Hardcoded buffer sizes in get_configsdir/formatex replaced with charsmax()
 *                    * FIXED: Header version/date now matches #define VERSION
 *   7.16 2026-02-20 - Index out of bounds fix
 *                    * FIXED: Runtime error 4 (index out of bounds) in fn_loopquery/fn_query_parallel
 *                    + CHANGED: All player arrays from [MAX_PLAYERS] to [MAX_PLAYERS+1] (off-by-one safety)
 *                    + ADDED: Bounds checks on all functions receiving player ID parameter
 *   7.15 2026-02-19 - Performance fix: deferred enforcement
 *                    * FIXED: clc_cvarvalue2 opcode processing taking 160-185ms (froze entire server frame)
 *                    + CHANGED: Enforcement now deferred to next frame via set_task(0.0) — no longer blocks opcode handler
 *                    - REMOVED: Debug log_amx calls in fn_querycvar, fn_firstcomplete, fn_start_monitoring
 *   7.14 2026-02-18 - fps_max range update
 *                    + CHANGED: fps_max top-end raised from 500 to 750
 *   7.13 2026-02-17 - Cvar list cleanup
 *                    - REMOVED: 25 unnecessary cvars (rendering tweaks, engine-limited values)
 *                    + CHANGED: Enforced cvars reduced from 59 to 34
 *                    + CHANGED: Priority cvar list updated (replaced cl_yawspeed, cl_pitchspeed,
 *                      lightgamma, cl_bob with cl_pitchdown, cl_pitchup, cl_lc, cl_lw)
 *                    + CHANGED: cl_updaterate max raised from 120 to 200 (matches sv_maxupdaterate)
 *   7.12 2026-02-04 - Dynamic hud_takesshots enforcement
 *                    + CHANGED: hud_takesshots only enforced during competitive matches
 *   7.11 2026-01-20 - Discord notification grouping
 *                    + CHANGED: Group all cvar violations into single Discord embed per player
 *                    + ADDED: Track repeat violations with count per cvar
 *                    + ADDED: 5-second timed window before sending grouped notification
 *                    + CHANGED: ktp_cvar_discord now defaults to 1 (enabled)
 *                    * Matches KTPFileChecker v2.3 grouping technique
 *   7.10 2026-01-13 - Discord branding
 *                    * CHANGED: Discord embed title now includes :ktp: emoji for consistent branding
 *   7.9 2026-01-09 - Discord toggle
 *                    + ADDED: ktp_cvar_discord cvar (0/1) to disable Discord logging
 *                    * Default: 0 (disabled) to reduce Discord webhook spam
 *   7.8 2025-12-31 - Debug log cleanup
 *                    - REMOVED: fn_msginitial() debug logging (no longer needed)
 *   7.7 2025-12-20 - Shared Discord config via ktp_discord.inc
 *                    * CHANGED: Now uses ktp_discord.inc for Discord integration
 *                    * CHANGED: Config now loaded from discord.ini (same as other KTP plugins)
 *                    - REMOVED: fcos_discord_enabled and fcos_discord_webhook cvars
 *                    - REMOVED: Direct webhook code (replaced with relay pattern)
 *   7.6 2025-12-20 - cl_filterstuffcmd detection and warning system
 *                    + ADDED: Enforcement attempt tracking per player per cvar
 *                    + ADDED: After 3 failed enforcement attempts, shows warning message
 *                    + ADDED: Warning explains cl_filterstuffcmd must be 0 and how to fix
 *                    + ADDED: Announcement to all players when enforcement is blocked
 *                    * CHANGED: Stops spamming chat after warning is shown once per cvar
 *                    * CHANGED: Resets tracking when player fixes the cvar value
 *   7.5 2025-12-08 - Timing fixes and debug improvements
 *                    * FIXED: Moved fn_servermessage() to plugin_cfg() for proper timing
 *                    + ADDED: Debug logging to fn_msginitial() for troubleshooting
 *                    + ADDED: is_user_connected() safety check before client prints
 *                    * CHANGED: "Initial check complete" now uses print_chat instead of print_console
 *                    * BRANDING: Updated references from "KTPAMXX" to "KTP AMX"
 *   7.4 2025-12-02 - Priority-based periodic monitoring system
 *                    + ADDED: Periodic cvar queries to trigger ReHLDS pfnClientCvarChanged hook
 *                    + ADDED: Priority cvar system - 9 critical cvars checked every 2 seconds
 *                      (m_pitch, cl_yawspeed, cl_pitchspeed, lightgamma, cl_bob,
 *                       cl_updaterate, cl_cmdrate, rate, ex_interp)
 *                    + ADDED: Standard cvar rotation - 25 cvars cycled through every 1 second each
 *                    * PERFORMANCE: ~3 queries/second per player (engine limited to 1 callback/frame)
 *                    * DETECTION: Priority cvars full cycle ~4.5s, standard cvars full cycle ~25s
 *   7.3 2025-11-29 - Bug fixes and chat announcements
 *                    * FIXED: Cvar callback now looks up cvar by name (async query fix)
 *                    + ADDED: Chat announcement to all players when cvar is corrected
 *   7.2 2025-11-28 - Updated cvar list and values
 *                    + ADDED: gl_round_down (value: 3)
 *                    + ADDED: hud_takesshots (value: 1)
 *                    * FIXED: lightgamma min from 1.7 to 1.81
 *                    * FIXED: ex_interp max from 0.04 to 0.03
 *                    * Total monitored cvars: 59 (51 exact + 8 ranges)
 *   7.1 2025-11-28 - Pure enforcement - All punishments removed + Discord logging
 *                    + ADDED: /cvar command for manual cvar check
 *                    + ADDED: Discord webhook logging via cURL (optional)
 *                    + ADDED: fcos_discord_enabled cvar (0/1)
 *                    + ADDED: fcos_discord_webhook cvar (webhook URL)
 *                    - REMOVED: All punishment cvars (warn, name change, slay)
 *                    - SIMPLIFIED: Pure enforcement (auto-correct) + logging only
 *   7.0 2025-11-28 - MAJOR UPGRADE: Real-time detection with KTP AMX - Simplified & Optimized
 *                    + ADDED: client_cvar_changed() forward for REAL-TIME detection of ALL cvars
 *                    + PERFORMANCE: 100% real-time detection - no periodic polling overhead
 *                    + PERFORMANCE: Instant detection for all cvars (< 1 second response time)
 *                    * REQUIRES: KTP AMX with pfnClientCvarChanged callback
 *                    - REMOVED: Backwards compatibility code (ReAPI, periodic polling)
 *                    - REMOVED: Kick/ban punishment system (enforcement only)
 *                    - REMOVED: MOTD warning system (console logging only)
 *                    - REMOVED: Priority tier system (not needed with real-time)
 */

#include <amxmodx>
#include <amxmisc>
#include <ktp_discord>
#include <ktp_version_reporter>
// Forward signatures, so a KTPMatchHandler change fails this compile instead of misreading arguments.
#include <ktp_matchhandler>

// ============================================================================
// PLUGIN INFORMATION
// ============================================================================

#define PLUGIN_NAME    "KTP Cvar Checker"
#define PLUGIN_VERSION "7.53"
#define PLUGIN_AUTHOR  "Nein_"

// ============================================================================
// CONSTANTS & DEFINES
// ============================================================================

// File configuration
new const gs_FILENAME[] = "ktp_cvar";
new const gs_FILETYPE[] = ".cfg";

// Special cvar values
new const inverse_p[] = "-0.022";

// Longest client value judged at all. Core floatstr() returns 0.0 for 60+
// characters, which would pass every "must be 0" rule.
#define CLIENT_VALUE_MAX_LEN 32
// A client's answer for a cvar it does not register. It parses to 0.0 as it always
// has; treating it as malformed would correct every client on every poll.
new const CVAR_ABSENT_REPLY[] = "Bad CVAR request";
// Room for a refused answer in the log and embed: past CLIENT_VALUE_MAX_LEN, so a
// too-long one still reads as too long after the cut.
#define RAW_ANSWER_LEN 40
// Shorter in the public line, which with the longest name and cvar must stay inside
// the 127 bytes a client shows of one message.
#define CHAT_ANSWER_LEN 24

// Array size constants
#define TOTAL_CVARS 32
#define MIN_MAX_CVAR_START 25
#define ALT_VALUES_COUNT 7

// Positions in gs_cvars[]; tools/check_cvar_tables.py fails CI if they drift.
#define HUD_TAKESSHOTS_INDEX 9
#define M_PITCH_INDEX 10

// Priority-based monitoring intervals (1 query per tick due to engine limitation)
// v7.27: priority interval 0.5 → 0.3s to absorb the 8 promoted visual cvars —
// netcode cvars keep a ~4.5s full cycle (was 3.5s) while the visual-cheat set
// drops from a 31s cycle to 4.5s (a scripted toggle-peek fit comfortably in 31s).
#define PRIORITY_CHECK_INTERVAL 0.3   // Priority cvar rotation: full cycle = PRIORITY_CVARS_COUNT * this
#define STANDARD_CHECK_INTERVAL 1.0   // Standard cvar rotation: full cycle = gi_standardCvarCount * this
#define INITIAL_SWEEP_INTERVAL  0.3   // Initial-sweep query spacing (README/CHANGELOG timing math keys off this)

#define PRIORITY_CVARS_COUNT 13

// Discord notification grouping
#define DISCORD_DELAY 5.0          // Delay to batch violations before sending Discord
#define MAX_CVAR_VIOLATIONS 32     // Max unique cvars to buffer per player
#define MAX_CVAR_NAME_LEN 32       // Max cvar name length
#define EMBED_ROW_ROOM 128         // Kept free in the embed: one more row and the "and N more" line
#define TASK_DISCORD_SEND 4000     // Task ID offset for Discord send timer

// ============================================================================
// CVAR POINTERS
// ============================================================================

// Discord toggle (separate from global discord.ini - allows disabling cvar spam specifically)
new gp_cvar_discord
new gp_cvar_match_competitive

// Silent-client tripwire thresholds (see liveness section for the math)
new gp_cvar_silent_queries
new gp_cvar_silent_grace

// KTP: Trie for O(1) cvar name → index lookup (replaces O(n) linear scan)
new Trie:g_cvarIndexTrie

// Discord config now loaded via ktp_discord.inc

// ============================================================================
// PLAYER DATA ARRAYS
// ============================================================================

new bool:gb_FirstCheckComplete[MAX_PLAYERS + 1]
new bool:gb_StopChecking[MAX_PLAYERS + 1]
new gi_cvarnumID[MAX_PLAYERS + 1]

// Periodic monitoring state
new gi_priority_cvar_index[MAX_PLAYERS + 1]  // Current index in priority cvar rotation
new gi_standard_cvar_index[MAX_PLAYERS + 1]  // Current index in standard cvar rotation

// Enforcement attempt tracking (detect cl_filterstuffcmd blocking)
new gi_enforce_attempts[MAX_PLAYERS + 1][TOTAL_CVARS]  // Count of failed enforcement attempts per cvar
new bool:gb_filterstuff_warned[MAX_PLAYERS + 1][TOTAL_CVARS]  // Already showed warning for this cvar
new bool:gb_hasViolations[MAX_PLAYERS + 1]  // Dirty flag: skip enforcement reset on disconnect if no violations
#define MAX_ENFORCE_ATTEMPTS 3  // After this many attempts, show cl_filterstuffcmd warning

// Deferred enforcement (moves expensive work out of opcode handler to prevent frame freezes)
// Uses per-cvar bitmask to queue multiple violations per player per frame
#define TASK_DEFER_ENFORCE 3000
// v7.44: one global task, not per player -- the flush closes every client's slice at once.
#define TASK_NETFLUSH_MINUTE 9100
// 10 s: the engine's own net: windows are 10 s, so each client slice sits on one of them; and
// a respawn wave is ~8 s, so a complaint typed after respawning names the slice before it.
#define NETFLUSH_MINUTE_SECS 10.0
new g_deferPending[MAX_PLAYERS + 1]        // bits 0-31: cvar indices needing enforcement
new g_deferPendingHi[MAX_PLAYERS + 1]      // indices from 32 up; unused until the table outgrows one cell
new Float:g_deferValue[MAX_PLAYERS + 1][TOTAL_CVARS]     // player's bad value per cvar
// The answer as text for an exact rule or a refused answer, empty for a range value.
// Written on every defer and read only while its pending bit is set, so it needs no clear.
new g_deferRaw[MAX_PLAYERS + 1][TOTAL_CVARS][RAW_ANSWER_LEN]
// Which bound a range cvar crossed, bit (cvar_index - MIN_MAX_CVAR_START): set
// means the ceiling (correction is gs_altvalues[]), clear means the floor
// (gs_calvalues[]). The correction is resolved to the bound's own STRING at
// enforcement time and never carried as a float -- formatting a float back
// into a string is the defect fn_enforce_cvar describes.
new g_deferCeiling[MAX_PLAYERS + 1]

// ============================================================================
// GLOBAL VARIABLES
// ============================================================================

// File paths
new gs_directory[64]
new gs_fcosconfigfile[128]

// Player info (reused across functions)
new gs_logname[32]
new gs_logauthid[35]
new gs_logip[16]

// Discord violation buffering for grouped notifications — one buffer PER PLAYER
// (v7.31). A single global buffer let two players violating in the same 5s window
// evict and fragment each other's embed — the common case at match start, not an
// edge case. Slot is the index; identity is re-verified on authid for slot reuse.
#define DISCORD_NAME_LEN   32
#define ESCAPED_NAME_LEN   (DISCORD_NAME_LEN * 2)  // Every character of a name can take a backslash
#define DISCORD_AUTHID_LEN 35
#define DISCORD_IP_LEN     22
new const gs_MARKDOWN_CHARS[] = "\*_~`|[]()<>#"
new g_discordPlayerName[MAX_PLAYERS + 1][DISCORD_NAME_LEN]
new g_discordPlayerAuthid[MAX_PLAYERS + 1][DISCORD_AUTHID_LEN]
new g_discordPlayerIp[MAX_PLAYERS + 1][DISCORD_IP_LEN]
new g_discordCvarNames[MAX_PLAYERS + 1][MAX_CVAR_VIOLATIONS][MAX_CVAR_NAME_LEN]
new Float:g_discordCvarValues[MAX_PLAYERS + 1][MAX_CVAR_VIOLATIONS]      // Player's bad value
new g_discordCvarRaw[MAX_PLAYERS + 1][MAX_CVAR_VIOLATIONS][RAW_ANSWER_LEN]  // Shown instead of the value when not empty
#define CORRECTION_LEN 16   // longest table string is "100000"; "-0.022" for m_pitch
new g_discordCvarCorrected[MAX_PLAYERS + 1][MAX_CVAR_VIOLATIONS][CORRECTION_LEN]  // Corrected-to value, the bound's own string

// What the player was told to type when a cvar went BLOCKED. Only meaningful
// while gb_filterstuff_warned is set for the same slot and cvar.
new gs_blockedRequired[MAX_PLAYERS + 1][TOTAL_CVARS][CORRECTION_LEN]
// Authid whose blocks survive the map change in progress on this slot.
new gs_blockCarryAuthid[MAX_PLAYERS + 1][44]
new g_discordCvarCounts[MAX_PLAYERS + 1][MAX_CVAR_VIOLATIONS]            // Repeat count per cvar
new g_discordViolationCount[MAX_PLAYERS + 1]                              // Unique cvars in buffer
new bool:g_discordPending[MAX_PLAYERS + 1]

// ============================================================================
// CVAR CHECKING ARRAYS
// ============================================================================

// Priority cvars: checked every PRIORITY_CHECK_INTERVAL (movement/network/visual exploits)
// v7.25: cl_lc and cl_lw removed from enforcement after deep audit confirmed
// no exploit surface (either flag = 0 is a strict self-handicap on the shooter).
// See KTPReHLDS sv_user.cpp:1284,1492 — gates lag-comp rewind on shooter's flags.
// AC detection rules don't depend on these. Player-asked permitting; documented
// trade-off in KTP Cvar List.
// v7.27: visual-cheat cvars promoted from the standard tier (review 2026-07-05
// #15) — at the 31s standard cycle a scripted toggle-peek-revert (fullbright/
// picmip peek for a few seconds) fit between checks. Render/visibility toggles
// now rotate with the netcode set.
new gs_priority_cvars[PRIORITY_CVARS_COUNT][] = {
"m_pitch", "cl_pitchdown", "cl_pitchup", "cl_updaterate", "cl_cmdrate",
"rate", "ex_interp",
"r_fullbright", "r_lightmap", "gl_monolights", "gl_overbright", "gl_picmip",
"r_drawentities"
}

// All cvars (for initial check and reference)
// Exact-value cvars first, then range cvars from MIN_MAX_CVAR_START to the end.
//
// Every entry must be a cvar the DoD client actually registers. One it lacks
// answers "Bad CVAR request", which parses to 0.0 and silently passes a rule of 0.
//
// v7.24 (2026-04-28): re-added 7 cvars dropped in v7.13 (2026-02-17) under the
// false rationale "engine-limited values." All actually register with
// `pfnRegisterVariable(..., 0)` — flag 0 means no FCVAR_SERVER, no clamp,
// freely settable client-side. The keyboard-look set (cl_pitchspeed through
// m_side — defeats alias-based no-recoil pulse scripts at cl_pitchspeed=9999 +
// 1000fps) and the visual set (gl_picmip through r_traceglow — gl_picmip enforced at 0 defeats picmip
// wallhack; r_glowshellfreq enforced at 2.2 = DoD default for integrity
// check only; r_traceglow enforced at 0 = its actual default).
//
// v7.25 (2026-04-28): removed cl_lc and cl_lw from enforcement after
// engine-source audit confirmed no exploit surface. HUD_TAKESSHOTS_INDEX and
// M_PITCH_INDEX shifted -2 (was 16,17 → now 14,15). MIN_MAX_CVAR_START shifted
// 33→31 to keep range cvars at logically the same positions.
//
// v7.26 (2026-04-29): r_glowshellfreq enforced value 0 → 2.2 (the actual DoD
// engine default). The original v7.24 rationale claimed enforcing 0 would
// "disable the entire glow-shell rendering path that ESPs hooked," but that
// reasoning broke twice: (1) DoD genuinely uses glow shells on flag carriers
// (gameplay element), so forcing 0 changes what players see vs. what the game
// designers shipped, and (2) clients with the natural default 2.2 were being
// kicked by the cvar checker for being "non-compliant" — friction without
// security benefit (an ESP attacker would just set 0 too). Enforcing the
// actual default keeps the integrity check (catches autoexec overrides) while
// removing the false-positive kick path.
//
// v7.30 (2026-07-11): removed cl_mousegrab from enforcement. It's a client-only
// SDL pointer-grab cvar (server never reads it — no netcode/hitreg/aim surface;
// aim deltas come from m_rawinput/recenter, not grab). The only retention
// rationale was MOSS compat, obsolete under KTPAntiCheat. Enforcing 1 forced
// windowed-mode players' cursor to catch monitor corners / break on alt-tab +
// multi-monitor and pushed them toward exclusive-fullscreen GL — the AntiCheat's
// screenshot-blind mode — so enforcement actively worked against capturability.
// Edge cases (accidental click-out mid-round) are pure self-handicaps, same as
// the v7.25 cl_lc/cl_lw removal. TOTAL_CVARS 38→37, MIN_MAX_CVAR_START 31→30,
// HUD_TAKESSHOTS/M_PITCH indices −1, STANDARD_CVARS_COUNT 23→22.
new gs_cvars[TOTAL_CVARS][] = {
"cl_bobcycle", "cl_bobup",
"cl_pitchdown", "cl_pitchup", "cl_showevents", "gl_clear",
"gl_d3dflip", "gl_monolights", "gl_overbright",
"hud_takesshots", "m_pitch", "r_drawentities", "r_drawviewmodel",
"r_dynamic", "r_fullbright", "r_lightmap", "s_show",
"cl_pitchspeed", "cl_yawspeed", "cl_anglespeedkey", "m_side",
"gl_picmip", "r_glowshellfreq", "r_traceglow",
"texgamma", "lightgamma", "cl_bob", "cl_updaterate",
"cl_cmdrate", "rate", "ex_interp", "fps_max"
}

// Standard cvars (non-priority): checked via rotation every 1.0 seconds.
// DERIVED at init as gs_cvars minus gs_priority_cvars -- it used to be a
// hand-typed list that every cvar add/remove/retier had to be replayed into,
// with nothing checking the two agreed.
new gi_standardCvarIdx[TOTAL_CVARS]
new gi_standardCvarCount

new gs_calvalues[TOTAL_CVARS][] = {
"0.8", "0.5", "89", "89", "0", "0",
"0", "0", "0",
"1", "0.022", "1", "1",
"1", "0", "0", "0",
"225", "210", "0.67", "0.8",
"0", "2.2", "0",                  // gl_picmip, r_glowshellfreq, r_traceglow — see v7.26 note above for r_glowshellfreq=2.2 rationale
"2", "1.809", "0", "100",
"100", "100000", "0.01", "60"
}

// Range cvar upper bounds (paired with gs_calvalues lower bounds for indices >= MIN_MAX_CVAR_START).
// Index → range cvar:
//   0: lightgamma  (cal=1.809 → alt=3)
//   1: cl_bob      (cal=0     → alt=0.01)
//   2: cl_updaterate (cal=100 → alt=120)
//   3: cl_cmdrate  (cal=100   → alt=1000)   v7.25: was 500, raised to enable input-resolution testing
//   4: rate        (cal=alt=100000, locked single value)
//   5: ex_interp   (cal=0.01 → alt=0.05)   floor = one packet at cl_updaterate's floor (1/100); a FIXED string,
//                                          never derived per client -- tools/check_interp_pairing.py holds it
//   6: fps_max     (cal=60    → alt=750)
new gs_altvalues[ALT_VALUES_COUNT][] = {
"3", "0.01", "120", "1000", "100000", "0.05", "750"
}

// Pre-converted float arrays (performance optimization)
new Float:gf_calvalues[TOTAL_CVARS]
new Float:gf_altvalues[ALT_VALUES_COUNT]

// v7.27: initial-sweep query order — priority cvars first, then the rest.
// The old sweep walked gs_cvars[] in declaration order, so the cvars that
// matter most could sit at the tail of an ~11s sweep.
new g_queryOrder[TOTAL_CVARS]

// v7.27: /cvar re-entrancy guard — spamming the command stacked concurrent
// query chains sharing one gi_cvarnumID counter.
new bool:gb_initialCheckRunning[MAX_PLAYERS + 1]

// v7.28: silent-client liveness tripwire. A client that answers NO cvar
// queries produces zero callbacks — previously zero logs, zero enforcement,
// zero tripwire (the one clean bypass). Count consecutive unanswered queries;
// any response resets. Alert-only by fleet audit policy — never a kick.
new gi_unansweredQueries[MAX_PLAYERS + 1]     // consecutive queries with no response
new Float:gf_silenceStart[MAX_PLAYERS + 1]    // gametime of first query in current streak
new Float:gf_putinTime[MAX_PLAYERS + 1]       // gametime at putinserver (grace anchor)
new bool:gb_silentAlerted[MAX_PLAYERS + 1]    // one alert per silent streak

// v7.28: response dedup. The engine dispatches the query callback
// (fn_querycvar) then the client_cvar_changed forward back-to-back for the
// SAME response message (KTPReHLDS SV_ParseCvarValue2) — steady state was
// validating every response twice. fn_querycvar sets this; the forward
// consumes it and skips. Stale-mark edge (forward suppressed by the AMXX
// ingame guard) at worst skips one opportunistic validation — the next
// rotation query covers it.
new bool:gb_queryJustHandled[MAX_PLAYERS + 1]

// v7.29: per-tier liveness — closes the selective-blocking residual 7.28
// documented. A client answering only one rotation tier (e.g. everything
// EXCEPT the 0.3s visual tier, where the wallhack-relevant cvars live)
// resets the global counter forever while the blocked tier stays
// unvalidated. Each tier's counter resets only on a response resolved to
// that tier; the check is time-primary (both rotations have different
// cadences) with a minimum-query floor so it can't fire off a stall.
#define TIER_PRIORITY 0
#define TIER_STANDARD 1
#define TIER_SILENT_MIN_QUERIES 30
new gi_unansweredTier[MAX_PLAYERS + 1][2]
new Float:gf_tierSilenceStart[MAX_PLAYERS + 1][2]
new bool:gb_tierAlerted[MAX_PLAYERS + 1][2]
new bool:gb_isPriorityCvar[TOTAL_CVARS]
new gp_cvar_silent_tier_secs

// v7.33: cl_lc/cl_lw observation — log-only, never enforced (v7.25 removed both
// from enforcement deliberately: either flag at 0 only self-handicaps the
// shooter). The engine gates lag comp on BOTH flags — SV_SetupMove returns
// before any rewind when lw or lc is 0 — and an ABSENT userinfo key parses as
// 0, so a player can be uncompensated without ever touching a cvar. Read
// straight from userinfo, the same string the engine parses: no query-rotation
// traffic, no tier-array changes. Exceptions and transitions only — a 1/1
// player writes no line (per-player connect logging was removed in 7.21 over
// disk-write volume).
#define LAGCOMP_UNKNOWN -1
// Netcode observation (v7.34). Initial value for the cached netcode reads.
// It is NOT a gate and must never be compared against: cl_updaterate is
// str_to_num of an attacker-settable userinfo string, so `setinfo
// cl_updaterate -1` reproduces this value exactly and any `== NETOBS_UNKNOWN`
// test would let a player switch their own observation off. Use
// gb_netobsSampled. (LAGCOMP_UNKNOWN can gate safely only because
// fn_lagcomp_read returns 0..3 and can never collide.)
#define NETOBS_UNKNOWN -1

// ============================================================================
// NETCODE SNAPSHOT (v7.40) -- persist what the rotation already polls.
//   The five net cvars (cl_updaterate cl_cmdrate rate ex_interp fps_max) sit
//   contiguously at the tail of gs_cvars; their last answered values are kept
//   per player and logged as one NETOBS_SNAPSHOT line when all five are first
//   known, on every later change, and at match start / half end / match end
//   carrying the match id and half -- so a half can be joined to the settings
//   the client ran in it. The same boundaries close the engine's per-client
//   net slice (`ktp_net_flush <match> <half>`). Log-only, enforces nothing.
// ============================================================================
#define NETSNAP_COUNT 5
#define NETSNAP_LEN 12
#define NETSNAP_ALL ((1 << NETSNAP_COUNT) - 1)
new gi_netSnapFirst = -1                 // gs_cvars index of cl_updaterate, derived at init
new gs_netSnap[MAX_PLAYERS + 1][NETSNAP_COUNT][NETSNAP_LEN]
new gi_netSnapKnown[MAX_PLAYERS + 1]     // bitmask over the five
new gs_netMatchId[64]
new gi_netHalf
// Set at go-live, cleared at every half/match close and per map; a task cannot stand in for it.
new bool:gb_netHalfLive
// Guards float equality at the boundary (ex_interp 0.01 vs 1/100). Sized for
// float representation error, which is ~1e-9 at these magnitudes -- 1e-4 was
// three orders larger than that and silently excused a real 0.1ms shortfall.
#define INTERP_EPSILON 0.000001

// Observe-only cvars (v7.34): queried once at settle, logged, NEVER enforced.
// Kept OUT of gs_cvars deliberately -- everything in that array is validated
// against gs_calvalues and corrected, and these have no defensible enforced
// value. The point is to see what players run, not to make them run something.
#define OBSERVE_CVARS_COUNT 2
#define LAGCOMP_BOTH_ON 3
new gi_lagcompState[MAX_PLAYERS + 1]   // LAGCOMP_UNKNOWN until sampled, else (lc | lw<<1)
new gi_netRate[MAX_PLAYERS + 1]        // cache only -- never gate on its value
new gi_netUpdaterate[MAX_PLAYERS + 1]  // cache only -- never gate on its value
new bool:gb_netobsSampled[MAX_PLAYERS + 1]
new Float:gf_netInterp[MAX_PLAYERS + 1]     // last ex_interp seen via the QUERY path
new bool:gb_netInterpSeen[MAX_PLAYERS + 1]
new bool:gb_netInterpWarned[MAX_PLAYERS + 1] // debounce: ex_interp is re-queried every priority cycle
new gi_exInterpIdx                           // derived; -1 if ex_interp leaves gs_cvars
// Engine-owned rate clamp, resolved lazily -- 0 means "not found", which the
// reader turns into "no clamp" rather than a runtime error on a null pcvar.
new gp_cvar_sv_minupdaterate
new gp_cvar_sv_maxupdaterate

// v7.36: set by client_infochanged, consumed by the priority rotation task.
// A plain bool and not a one-shot set_task on purpose: extension mode clears
// the task manager mid-activation (after forwards run, before plugin_cfg), so
// a one-shot armed from a forward can vanish silently — the flag persists
// until a rotation tick reads it.
new bool:gb_infoDirty[MAX_PLAYERS + 1]

// cl_nopred and cl_nodelta were queried here from 7.34 to 7.37 and answered
// "Bad CVAR request" every single time -- the DoD client does not register them.
// cl_upspeed (7.46) is here and not in gs_cvars because no value has been ruled
// for it, and every name in that array is corrected to one. Observe first.
new gs_observe_cvars[OBSERVE_CVARS_COUNT][] = { "cl_cmdbackup", "cl_upspeed" }
// One sanity line per map LOAD, keyed on this bool and not the map name:
// halftime and every OT round changelevel to the SAME map, and extension-mode
// globals survive the changelevel — a name compare stays silent for exactly
// the halves that matter. plugin_init re-fires per map change and resets it.
new bool:gb_lagcompHeartbeatDone
new bool:gb_netobsHeartbeatDone

// ============================================================================
// PLUGIN INITIALIZATION
// ============================================================================

// KTPMatchHandler binds these optionally by name and by PLUGIN_NAME, so a rename
// silently turns its .ready refusal off (check_blocked_bridge.py holds them).
#define KTP_CVAR_LIBRARY "ktp_cvar_checker"

public plugin_natives() {
	register_library(KTP_CVAR_LIBRARY)
	register_native("ktp_cvar_get_blocked", "_native_get_blocked")
}

public plugin_init() {
	register_plugin(PLUGIN_NAME, PLUGIN_VERSION, PLUGIN_AUTHOR)
	KTP_RegisterVersion(PLUGIN_NAME, PLUGIN_VERSION)
	register_cvar("ktp_cvar_version", PLUGIN_VERSION, FCVAR_SERVER | FCVAR_SPONLY)

	// Discord toggle - enabled by default (now uses grouped notifications to reduce spam)
	gp_cvar_discord = register_cvar("ktp_cvar_discord", "1")

	// Silent-client tripwire. 300 unanswered ≈ 69s of total silence at the
	// steady ~4.3 q/s cadence — deliberately past the 60s engine timeout so a
	// dead connection is dropped before we alert; a query-blocking client
	// keeps sending move packets, never times out, and always gets here.
	// 0 disables. Grace covers slow loaders whose queued queries answer late.
	gp_cvar_silent_queries = register_cvar("ktp_cvar_silent_queries", "300")
	gp_cvar_silent_grace = register_cvar("ktp_cvar_silent_grace", "60.0")

	// Per-tier silence window (seconds). Time-primary because the two
	// rotations run at different cadences (priority ~3.3 q/s, standard
	// ~1 q/s); 90s means both tiers alert on comparable wall-clock silence.
	// 0 disables the tier tripwire (the global one keeps working).
	gp_cvar_silent_tier_secs = register_cvar("ktp_cvar_silent_tier_secs", "90.0")

	// Map full-list indexes to tiers once — name-compare at init avoids any
	// ordering dependency on the trie build (a one-time nested compare).
	for (new p = 0; p < PRIORITY_CVARS_COUNT; p++) {
		for (new i = 0; i < TOTAL_CVARS; i++) {
			if (equal(gs_priority_cvars[p], gs_cvars[i])) {
				gb_isPriorityCvar[i] = true
				break
			}
		}
	}

	gi_standardCvarCount = 0
	for (new i = 0; i < TOTAL_CVARS; i++) {
		if (!gb_isPriorityCvar[i])
			gi_standardCvarIdx[gi_standardCvarCount++] = i
	}

	// A short count means a gs_priority_cvars entry matched nothing in gs_cvars
	// (typo, or a rename applied to one list only). The real cvar then falls into
	// the standard tier instead of priority -- silently demoted to the slow
	// rotation -- and the priority rotation burns a slot querying a name no
	// client has.
	if (gi_standardCvarCount != TOTAL_CVARS - PRIORITY_CVARS_COUNT) {
		log_amx("[%s] CVAR TIER MISMATCH: %d standard, expected %d -- a priority name does not exist in gs_cvars",
			PLUGIN_NAME, gi_standardCvarCount, TOTAL_CVARS - PRIORITY_CVARS_COUNT)
	}

	// Derived, not hardcoded: indices in gs_cvars have shifted on most tier edits
	// (7.13, 7.24, 7.25, 7.30), and a stale constant would silently point the
	// interp check at a different cvar rather than fail.
	gi_exInterpIdx = -1
	for (new i = 0; i < TOTAL_CVARS; i++) {
		if (equal(gs_cvars[i], "ex_interp")) {
			gi_exInterpIdx = i
			break
		}
	}
	if (gi_exInterpIdx == -1) {
		log_amx("[%s] NETOBS: ex_interp not in gs_cvars -- interp pairing check is INERT",
			PLUGIN_NAME)
	}

	// Derived the same way: the snapshot reads gs_cvars by offset from
	// cl_updaterate, so the five must be contiguous and in this order.
	gi_netSnapFirst = -1
	for (new i = 0; i + NETSNAP_COUNT <= TOTAL_CVARS; i++) {
		if (equal(gs_cvars[i], "cl_updaterate") && equal(gs_cvars[i + 1], "cl_cmdrate")
			&& equal(gs_cvars[i + 2], "rate") && equal(gs_cvars[i + 3], "ex_interp")
			&& equal(gs_cvars[i + 4], "fps_max")) {
			gi_netSnapFirst = i
			break
		}
	}
	if (gi_netSnapFirst == -1) {
		log_amx("[%s] NETOBS: net cvars not contiguous in gs_cvars -- NETOBS_SNAPSHOT is INERT",
			PLUGIN_NAME)
	}
	// Globals load as 0, and 0 is a VALID sampled lagcomp state (lc=0, lw=0) —
	// the unknown sentinel must be set explicitly or an unsampled slot reads as
	// the exact population this feature hunts. Re-fires per map change in
	// extension mode; putinserver re-arms the sample for players who stay.
	for (new i = 1; i <= MAX_PLAYERS; i++) {
		gi_lagcompState[i] = LAGCOMP_UNKNOWN
		gi_netRate[i] = NETOBS_UNKNOWN
		gi_netUpdaterate[i] = NETOBS_UNKNOWN
		gb_netobsSampled[i] = false
		gb_netInterpSeen[i] = false
		gb_netInterpWarned[i] = false
		gb_infoDirty[i] = false
	}
	gb_lagcompHeartbeatDone = false
	gb_netobsHeartbeatDone = false
	// The flush task dies with the map, so a half cannot still be live after a level change.
	gb_netHalfLive = false

	// Discord webhook logging now uses shared ktp_discord.inc

	// Register /cvar command for manual cvar check
	register_clcmd("say /cvar", "cmd_manual_check")
	register_clcmd("say_team /cvar", "cmd_manual_check")

	// Cache KTPMatchHandler's competitive mode cvar (may not exist yet at plugin_init)
	gp_cvar_match_competitive = get_cvar_pointer("ktp_match_competitive")

	register_dictionary("ktp_cvar.txt")
	get_configsdir(gs_directory, charsmax(gs_directory))
	formatex(gs_fcosconfigfile, charsmax(gs_fcosconfigfile), "%s/%s%s", gs_directory, gs_FILENAME, gs_FILETYPE)
	if (file_exists(gs_fcosconfigfile))
		server_cmd("exec %s", gs_fcosconfigfile)

	fn_init_float_arrays()
}

public plugin_cfg () {
	fn_servermessage()
	ktp_discord_load_config()
}

// ============================================================================
// INITIALIZATION FUNCTIONS
// ============================================================================

public fn_init_float_arrays() {
	// Build cvar name → index Trie for O(1) lookup in hot paths
	g_cvarIndexTrie = TrieCreate()
	for (new i = 0; i < TOTAL_CVARS; i++) {
		TrieSetCell(g_cvarIndexTrie, gs_cvars[i], i)
	}

	for (new i = 0; i < TOTAL_CVARS; i++) {
		gf_calvalues[i] = floatstr(gs_calvalues[i])
	}
	for (new i = 0; i < ALT_VALUES_COUNT; i++) {
		gf_altvalues[i] = floatstr(gs_altvalues[i])
	}

	// Build the initial-sweep order: priority cvars first, remainder after
	new bool:placed[TOTAL_CVARS]
	new orderPos = 0
	for (new p = 0; p < PRIORITY_CVARS_COUNT; p++) {
		new idx
		if (TrieGetCell(g_cvarIndexTrie, gs_priority_cvars[p], idx) && !placed[idx]) {
			g_queryOrder[orderPos++] = idx
			placed[idx] = true
		}
	}
	for (new i = 0; i < TOTAL_CVARS; i++) {
		if (!placed[i])
			g_queryOrder[orderPos++] = i
	}

	log_amx("[%s] Pre-converted %d cvar values to floats", PLUGIN_NAME, TOTAL_CVARS + ALT_VALUES_COUNT)
}

public fn_servermessage() {
	server_print("%L", LANG_SERVER, "FCOS_LANG_INFO_STARTUP", PLUGIN_NAME, PLUGIN_VERSION, PLUGIN_AUTHOR)
	server_print("%L", LANG_SERVER, "FCOS_LANG_SERVER_MSG1")
	if (file_exists(gs_fcosconfigfile))
		server_print("%L", LANG_SERVER, "FCOS_LANG_SERVER_MSG2")

	server_print("[%s] Monitoring %d cvars with priority-based system:", PLUGIN_NAME, TOTAL_CVARS)
	server_print("[%s] - Priority cvars (%d): checked every %.1f seconds", PLUGIN_NAME, PRIORITY_CVARS_COUNT, PRIORITY_CHECK_INTERVAL)
	server_print("[%s] - Standard cvars (%d): rotated every %.0f seconds", PLUGIN_NAME, gi_standardCvarCount, STANDARD_CHECK_INTERVAL)
	server_print("[%s] Enforcement: Auto-correct + console logging (Discord: %s)", PLUGIN_NAME, get_pcvar_num(gp_cvar_discord) ? "enabled" : "disabled")
}

// ============================================================================
// REAL-TIME CVAR DETECTION
// ============================================================================

/**
 * Real-time cvar change detection for ALL cvars
 * Requires KTP AMX with pfnClientCvarChanged callback
 *
 * @param id        Client index
 * @param cvar      Name of the cvar that changed
 * @param value     New value of the cvar
 */
public client_cvar_changed(id, const cvar[], const value[]) {
	// Validate player
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || gb_StopChecking[id])
		return PLUGIN_CONTINUE

	// Any response = client is answering queries
	fn_note_response(id)

	// Consume the dedup mark before any early return so it can't go stale
	new bool:handledByQuery = gb_queryJustHandled[id]
	gb_queryJustHandled[id] = false

	// Only check after initial check complete
	if (!gb_FirstCheckComplete[id])
		return PLUGIN_CONTINUE

	// fn_querycvar already validated this exact response — same engine message,
	// dispatched to the query callback one call before this forward
	if (handledByQuery)
		return PLUGIN_CONTINUE

	// Find cvar index via Trie (O(1) hash lookup instead of O(n) linear scan)
	new ci
	if (TrieGetCell(g_cvarIndexTrie, cvar, ci)) {
		fn_note_tier_response(id, ci)
		new Float:valueFromPlayer
		if (!fn_client_value(value, valueFromPlayer)) {
			fn_reject_client_value(id, ci, value)
			return PLUGIN_CONTINUE
		}

		if (ci >= MIN_MAX_CVAR_START) {
			fn_checkaltallowed(id, ci, cvar, valueFromPlayer,
				gf_calvalues[ci], gf_altvalues[ci - MIN_MAX_CVAR_START],
				value, gs_calvalues[ci])
		}
		else {
			fn_checkvalues(id, ci, cvar, valueFromPlayer,
				gf_calvalues[ci], value, gs_calvalues[ci])
		}
	}

	return PLUGIN_CONTINUE
}

// ============================================================================
// CLIENT EVENTS
// ============================================================================

public client_putinserver(id) {
	if (id < 1 || id > MAX_PLAYERS)
		return

	// Set BEFORE the bot/HLTV return: those slots are never sampled, and this
	// sentinel is the only thing that makes client_infochanged skip them —
	// the HLTV proxy DOES reach that forward (KTPAMXX excludes only
	// FL_FAKECLIENT), and a recycled slot must not inherit a sampled state
	gi_lagcompState[id] = LAGCOMP_UNKNOWN
	gi_netRate[id] = NETOBS_UNKNOWN
	gi_netUpdaterate[id] = NETOBS_UNKNOWN
	gb_netobsSampled[id] = false
	gb_netInterpSeen[id] = false
	gb_netInterpWarned[id] = false
	gi_netSnapKnown[id] = 0
	// A new connection can beat the previous occupant's disconnect cleanup —
	// a stale flag here would attribute the old occupant's edit to the new one
	gb_infoDirty[id] = false

	if (is_user_bot(id) || is_user_hltv(id))
		return

	gb_FirstCheckComplete[id] = false
	gb_StopChecking[id] = false
	gb_initialCheckRunning[id] = false
	gi_priority_cvar_index[id] = 0
	gi_standard_cvar_index[id] = 0

	// v7.28: don't trust the previous occupant's disconnect to have run —
	// clear enforcement, defer, and liveness state on slot (re)use, and kill
	// any tasks still keyed to this slot.
	remove_task(id)
	remove_task(id + 1000)
	remove_task(id + 2000)
	remove_task(id + TASK_DEFER_ENFORCE)
	g_deferPending[id] = 0
	g_deferPendingHi[id] = 0
	g_deferCeiling[id] = 0
	// v7.31: a new connection can beat the previous occupant's disconnect cleanup.
	// Flush any Discord batch still buffered on this slot (sent under the previous
	// occupant's stored identity) — this also clears the slot for the new player.
	flush_discord_violations(id)
	if (gb_hasViolations[id]) {
		// Same player back from a map change keeps their blocks; anyone else starts clean.
		new authid[44]
		get_user_authid(id, authid, charsmax(authid))
		new bool:carry = gs_blockCarryAuthid[id][0] != EOS && equal(authid, gs_blockCarryAuthid[id])
		for (new i = 0; i < TOTAL_CVARS; i++) {
			if (carry && gb_filterstuff_warned[id][i])
				continue
			gi_enforce_attempts[id][i] = 0
			gb_filterstuff_warned[id][i] = false
		}
		gb_hasViolations[id] = carry
	}
	gs_blockCarryAuthid[id][0] = EOS
	gi_unansweredQueries[id] = 0
	gf_silenceStart[id] = 0.0
	gf_putinTime[id] = get_gametime()
	gb_silentAlerted[id] = false
	gb_queryJustHandled[id] = false
	for (new t = 0; t < 2; t++) {
		gi_unansweredTier[id][t] = 0
		gf_tierSilenceStart[id][t] = 0.0
		gb_tierAlerted[id][t] = false
	}

	// v7.27: initial sweep starts at 1.0s (was 7.5s — a ~7.5s zero-enforcement
	// window per connect, repeatable by reconnecting). The sweep now queries
	// priority cvars first (g_queryOrder), so the cvars that matter are
	// checked within the first few seconds. Queries to a still-loading client
	// just queue in the reliable channel and answer once in-game.
	set_task(1.0, "fn_loopquery", id)

	// Start periodic monitoring after initial check completes
	set_task(10.0, "fn_start_monitoring", id)
}

public client_disconnected(id, bool:drop, message[], maxlen) {
	gb_StopChecking[id] = true
	remove_task(id)
	remove_task(id + 1000)  // priority monitoring task
	remove_task(id + 2000)  // standard monitoring task
	remove_task(id + TASK_DEFER_ENFORCE)  // deferred enforcement task
	g_deferPending[id] = 0
	g_deferPendingHi[id] = 0
	g_deferCeiling[id] = 0
	gb_FirstCheckComplete[id] = false
	gb_initialCheckRunning[id] = false
	gi_unansweredQueries[id] = 0
	gb_silentAlerted[id] = false
	gb_queryJustHandled[id] = false
	gi_lagcompState[id] = LAGCOMP_UNKNOWN
	gi_netRate[id] = NETOBS_UNKNOWN
	gi_netUpdaterate[id] = NETOBS_UNKNOWN
	gb_netobsSampled[id] = false
	gb_netInterpSeen[id] = false
	gb_netInterpWarned[id] = false
	gi_netSnapKnown[id] = 0
	gb_infoDirty[id] = false

	// Flush any pending Discord violations for this player (sends + clears the slot)
	if (g_discordPending[id]) {
		flush_discord_violations(id)
	}

	// Reset enforcement tracking (only loop if player had violations).
	// drop is false on a map change, which must not reopen .ready for halftime;
	// a real disconnect (drop true) clears everything.
	gs_blockCarryAuthid[id][0] = EOS
	if (gb_hasViolations[id]) {
		new bool:carry = false
		if (!drop) {
			for (new i = 0; i < TOTAL_CVARS; i++) {
				if (gb_filterstuff_warned[id][i]) {
					carry = true
					break
				}
			}
		}
		if (carry) {
			get_user_authid(id, gs_blockCarryAuthid[id], charsmax(gs_blockCarryAuthid[]))
			// STEAM_ID_LAN / VALVE_ID_LAN / STEAM_ID_PENDING are shared, so they cannot key a carry.
			if (containi(gs_blockCarryAuthid[id], "_ID_") != -1) {
				carry = false
				gs_blockCarryAuthid[id][0] = EOS
			}
		}
		for (new i = 0; i < TOTAL_CVARS; i++) {
			if (carry && gb_filterstuff_warned[id][i])
				continue
			gi_enforce_attempts[id][i] = 0
			gb_filterstuff_warned[id][i] = false
		}
		gb_hasViolations[id] = carry
	}
}

// ============================================================================
// MANUAL CVAR CHECK COMMAND
// ============================================================================

public cmd_manual_check(id) {
	if (!is_user_connected(id))
		return PLUGIN_HANDLED

	// Re-entrancy guard: a second /cvar while a sweep runs would stack a
	// concurrent query chain on the same gi_cvarnumID counter.
	if (gb_initialCheckRunning[id]) {
		client_print(id, print_console, "[%s] Cvar check already in progress...", PLUGIN_NAME)
		return PLUGIN_HANDLED
	}

	client_print(id, print_console, "[%s] Starting manual cvar check...", PLUGIN_NAME)
	fn_loopquery(id)
	return PLUGIN_HANDLED
}

// ============================================================================
// INITIAL CVAR CHECK
// ============================================================================

public fn_loopquery(id) {
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || is_user_bot(id) || is_user_hltv(id)) return
	if (gb_initialCheckRunning[id]) return
	gb_initialCheckRunning[id] = true
	gi_cvarnumID[id] = 0
	fn_query_parallel(id)
}

public fn_query_parallel(id) {
	if (id < 1 || id > MAX_PLAYERS) return
	if (gi_cvarnumID[id] >= TOTAL_CVARS) {
		fn_firstcomplete(id)
		return
	}

	// Send ONE query per tick (engine only processes ~1 callback per frame).
	// g_queryOrder puts the priority cvars at the front of the sweep.
	query_client_cvar(id, gs_cvars[g_queryOrder[gi_cvarnumID[id]]], "fn_querycvar")
	fn_note_query_sent(id)
	gi_cvarnumID[id]++

	if (gi_cvarnumID[id] < TOTAL_CVARS)
		set_task(INITIAL_SWEEP_INTERVAL, "fn_query_parallel", id)
	else
		fn_firstcomplete(id)
}

public fn_querycvar(id, const s_CVARNAME[], const s_VALUE[]) {
	if (id < 1 || id > MAX_PLAYERS) return
	fn_note_response(id)

	// Find cvar index via Trie (O(1) hash lookup instead of O(n) linear scan)
	new cvar_index
	if (!TrieGetCell(g_cvarIndexTrie, s_CVARNAME, cvar_index))
		return

	// The client_cvar_changed forward fires next for this same response —
	// mark it handled so we don't validate twice
	gb_queryJustHandled[id] = true

	fn_note_tier_response(id, cvar_index)
	fn_netsnap_note(id, cvar_index, s_VALUE)

	new Float:valueFromPlayer
	if (!fn_client_value(s_VALUE, valueFromPlayer)) {
		fn_reject_client_value(id, cvar_index, s_VALUE)
		return
	}

	if (cvar_index >= MIN_MAX_CVAR_START) {
		fn_checkaltallowed(id, cvar_index, s_CVARNAME, valueFromPlayer,
			gf_calvalues[cvar_index], gf_altvalues[cvar_index - MIN_MAX_CVAR_START],
			s_VALUE, gs_calvalues[cvar_index])
	}
	else {
		fn_checkvalues(id, cvar_index, s_CVARNAME, valueFromPlayer,
			gf_calvalues[cvar_index], s_VALUE, gs_calvalues[cvar_index])
	}
}

public fn_firstcomplete(id) {
	if (id < 1 || id > MAX_PLAYERS) return
	gb_initialCheckRunning[id] = false
	if (!gb_FirstCheckComplete[id]) {
		gb_FirstCheckComplete[id] = true
	}
}

// ============================================================================
// PERIODIC MONITORING SYSTEM
// ============================================================================

/**
 * Start periodic monitoring after initial check completes.
 * One cvar per tick per rotation; full cycle = list count * interval
 * (see PRIORITY_CHECK_INTERVAL / STANDARD_CHECK_INTERVAL).
 */
public fn_start_monitoring(id) {
	if (id < 1 || id > MAX_PLAYERS) return
	if (!is_user_connected(id) || gb_StopChecking[id])
		return

	// Ensure FirstCheckComplete is set — periodic monitoring should not be gated on initial check
	if (!gb_FirstCheckComplete[id]) {
		gb_FirstCheckComplete[id] = true
	}

	// Start priority cvar checks (one cvar per PRIORITY_CHECK_INTERVAL)
	set_task(PRIORITY_CHECK_INTERVAL, "fn_check_priority_cvars", id + 1000, "", 0, "b")

	// Start standard cvar rotation (one cvar per STANDARD_CHECK_INTERVAL)
	set_task(STANDARD_CHECK_INTERVAL, "fn_check_standard_cvars", id + 2000, "", 0, "b")

	// Removed: log_amx per-player monitoring start — 24 disk writes per match connect wave

	// One-shot cl_lc/cl_lw read now that the player has settled (userinfo is
	// long since parsed by this point); client_infochanged catches later flips
	fn_lagcomp_sample(id)
	fn_netobs_sample(id)
	fn_netobs_query_observed(id)
}

/**
 * Check one priority cvar per call (every PRIORITY_CHECK_INTERVAL)
 * These are the most critical anti-cheat cvars
 */
public fn_check_priority_cvars(taskid) {
	new id = taskid - 1000

	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || gb_StopChecking[id] || !gb_FirstCheckComplete[id])
		return

	// Consume any userinfo change deferred out of client_infochanged (v7.36:
	// the forward makes no reads — see fn_infochanged_process)
	fn_infochanged_process(id)

	// Send ONE query per tick (engine only processes ~1 callback per frame)
	new idx = gi_priority_cvar_index[id]
	query_client_cvar(id, gs_priority_cvars[idx], "fn_querycvar")
	fn_note_query_sent(id)
	fn_note_tier_query(id, TIER_PRIORITY)

	// Rotate to next priority cvar
	gi_priority_cvar_index[id] = (idx + 1) % PRIORITY_CVARS_COUNT
}

/**
 * Check one standard cvar per call (every STANDARD_CHECK_INTERVAL)
 * Cycles through all standard cvars via rotation
 */
public fn_check_standard_cvars(taskid) {
	new id = taskid - 2000

	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || gb_StopChecking[id] || !gb_FirstCheckComplete[id])
		return

	// Send ONE query per tick (engine only processes ~1 callback per frame)
	// Guards the modulo below: every cvar being priority would divide by zero.
	if (gi_standardCvarCount < 1)
		return

	new idx = gi_standard_cvar_index[id]
	query_client_cvar(id, gs_cvars[gi_standardCvarIdx[idx]], "fn_querycvar")
	fn_note_query_sent(id)
	fn_note_tier_query(id, TIER_STANDARD)

	// Rotate to next standard cvar
	gi_standard_cvar_index[id] = (idx + 1) % gi_standardCvarCount
}

// ============================================================================
// SILENT-CLIENT LIVENESS TRIPWIRE (v7.28)
// ============================================================================

/**
 * Called at every query_client_cvar site. Tracks consecutive unanswered
 * queries; crossing the threshold after the connect grace fires a one-shot
 * audit alert. Alert-only — a silent client is a review flag, not a kick.
 */
stock fn_note_query_sent(id) {
	if (gi_unansweredQueries[id] == 0)
		gf_silenceStart[id] = get_gametime()
	gi_unansweredQueries[id]++

	if (gb_silentAlerted[id])
		return

	new threshold = get_pcvar_num(gp_cvar_silent_queries)
	if (threshold <= 0 || gi_unansweredQueries[id] < threshold)
		return

	// Grace after putinserver — a still-loading client's queries queue in the
	// reliable channel and answer late; don't flag them
	if (get_gametime() - gf_putinTime[id] < get_pcvar_float(gp_cvar_silent_grace))
		return

	fn_alert_query_silence(id)
}

// Any response (query callback or forward) proves the client answers queries
stock fn_note_response(id) {
	// Recovery from a TOTAL-silence stretch (network stall, alt-tab, load
	// hitch) contaminated both tier counters — they kept accumulating while
	// tier alerts were suppressed. Reset them here or the sibling tier's
	// stale counter fires a false "selective blocking" accusation on its
	// next query, before that tier's own response arrives. A genuinely
	// selective client re-accumulates the blocked tier and fires ~90s later.
	if (gb_silentAlerted[id] || gi_unansweredQueries[id] >= TIER_SILENT_MIN_QUERIES) {
		for (new t = 0; t < 2; t++) {
			gi_unansweredTier[id][t] = 0
			gf_tierSilenceStart[id][t] = 0.0
			gb_tierAlerted[id][t] = false
		}
	}
	gi_unansweredQueries[id] = 0
	gb_silentAlerted[id] = false
}

/**
 * v7.29: tier-scoped query note. Time-primary threshold (the tiers run at
 * different cadences) with a minimum-query floor; suppressed while the
 * global total-silence alert is latched (total silence is the stronger,
 * already-fired signal — tier alerts are for the SELECTIVE case).
 */
stock fn_note_tier_query(id, tier) {
	if (gi_unansweredTier[id][tier] == 0)
		gf_tierSilenceStart[id][tier] = get_gametime()
	gi_unansweredTier[id][tier]++

	if (gb_tierAlerted[id][tier] || gb_silentAlerted[id])
		return

	// Not "selective" if the client is globally silent right now — the
	// embed's claim that other queries ARE being answered must be true
	// (also covers the global tripwire being disabled/raised).
	if (gi_unansweredQueries[id] >= TIER_SILENT_MIN_QUERIES)
		return

	new Float:windowSecs = get_pcvar_float(gp_cvar_silent_tier_secs)
	if (windowSecs <= 0.0 || gi_unansweredTier[id][tier] < TIER_SILENT_MIN_QUERIES)
		return
	if (get_gametime() - gf_tierSilenceStart[id][tier] < windowSecs)
		return
	if (get_gametime() - gf_putinTime[id] < get_pcvar_float(gp_cvar_silent_grace))
		return

	fn_alert_tier_silence(id, tier)
}

// A response resolved to a tracked cvar proves delivery for that cvar's tier
stock fn_note_tier_response(id, cvar_index) {
	new tier = gb_isPriorityCvar[cvar_index] ? TIER_PRIORITY : TIER_STANDARD
	gi_unansweredTier[id][tier] = 0
	gb_tierAlerted[id][tier] = false
}

// Discord renders markdown in an embed, so a name could carry a masked link or break the fields after it.
// Same helper as KTPFileChecker and KTPAdminAudit; keep the three alike.
stock bool:contain_char(const set[], c) {
	for (new i = 0; set[i] != EOS; i++) {
		if (set[i] == c)
			return true
	}
	return false
}

stock escape_markdown(const input[], output[], maxlen) {
	new pos = 0
	for (new i = 0; input[i] != EOS; i++) {
		if (contain_char(gs_MARKDOWN_CHARS, input[i])) {
			if (pos + 2 > maxlen)
				break
			output[pos++] = '\'
		}
		else if (pos + 1 > maxlen)
			break
		output[pos++] = input[i]
	}
	output[pos] = EOS
	return pos
}

stock fn_alert_tier_silence(id, tier) {
	gb_tierAlerted[id][tier] = true

	get_user_name(id, gs_logname, charsmax(gs_logname))
	get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
	get_user_ip(id, gs_logip, charsmax(gs_logip), 1)

	new tierName[12]
	copy(tierName, charsmax(tierName), tier == TIER_PRIORITY ? "priority" : "standard")
	new Float:window = get_gametime() - gf_tierSilenceStart[id][tier]

	log_amx("[%s] event=CVAR_TIER_SILENT tier=%s sid=%s name=%s ip=%s unanswered=%d window_s=%.1f",
		PLUGIN_NAME, tierName, gs_logauthid, gs_logname, gs_logip, gi_unansweredTier[id][tier], window)

	if (get_pcvar_num(gp_cvar_discord) && ktp_discord_is_enabled()) {
		new description[640], name[ESCAPED_NAME_LEN]
		escape_markdown(gs_logname, name, charsmax(name))
		formatex(description, charsmax(description),
			"**Player:** %s^n**SteamID:** %s^n**IP:** %s^n^n%d consecutive %s-tier cvar queries unanswered over %.0f seconds while OTHER queries are being answered — selective-blocking signature (that tier's cvars are unvalidated for this client). Tripwire only, no action taken.",
			name, gs_logauthid, gs_logip, gi_unansweredTier[id][tier], tierName, window)
		ktp_discord_send_embed_audit("<:KTP:1002382703020212245> CVAR Tier Silence", description, KTP_DISCORD_COLOR_RED)
	}
}

stock fn_alert_query_silence(id) {
	gb_silentAlerted[id] = true

	get_user_name(id, gs_logname, charsmax(gs_logname))
	get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
	get_user_ip(id, gs_logip, charsmax(gs_logip), 1)

	new Float:window = get_gametime() - gf_silenceStart[id]

	log_amx("[%s] event=CVAR_QUERY_SILENT sid=%s name=%s ip=%s unanswered=%d window_s=%.1f",
		PLUGIN_NAME, gs_logauthid, gs_logname, gs_logip, gi_unansweredQueries[id], window)

	if (get_pcvar_num(gp_cvar_discord) && ktp_discord_is_enabled()) {
		new description[640], name[ESCAPED_NAME_LEN]
		escape_markdown(gs_logname, name, charsmax(name))
		formatex(description, charsmax(description),
			"**Player:** %s^n**SteamID:** %s^n**IP:** %s^n^n%d consecutive cvar queries unanswered over %.0f seconds.^nClient is answering no cvar queries at all — enforcement is blind to it. Tripwire only, no action taken.",
			name, gs_logauthid, gs_logip, gi_unansweredQueries[id], window)
		ktp_discord_send_embed_audit("<:KTP:1002382703020212245> CVAR Query Silence", description, KTP_DISCORD_COLOR_RED)
	}
}

// ============================================================================
// LAG-COMP FLAG OBSERVATION (v7.33) — cl_lc/cl_lw, log-only
// ============================================================================

// Mirrors the engine parse: absent key = 0, else atoi != 0 (str_to_num("") is
// 0, so absent and "0" read alike). Userinfo is also the only correct source —
// the infochanged forward fires BEFORE the engine assigns cl->lw/lc, so
// engine-side state would return the PREVIOUS values on every transition.
stock fn_lagcomp_read(id) {
	new buf[16]
	get_user_info(id, "cl_lc", buf, charsmax(buf))
	new flags = (str_to_num(buf) != 0) ? 1 : 0
	get_user_info(id, "cl_lw", buf, charsmax(buf))
	if (str_to_num(buf) != 0)
		flags |= 2
	return flags
}

// Initial sample at monitoring start. The once-per-map-load sanity line exists
// because an exceptions-only feature that silently breaks reads identically to
// a fleet with no exceptions. The permanently connected HLTV proxy pins
// cl_lw/cl_lc to 1/1 (a standing known-good) but is never sampled — putinserver
// skips HLTV before scheduling monitoring.
stock fn_lagcomp_sample(id) {
	new flags = fn_lagcomp_read(id)
	gi_lagcompState[id] = flags

	if (!gb_lagcompHeartbeatDone) {
		gb_lagcompHeartbeatDone = true
		new map[32]
		get_mapname(map, charsmax(map))
		get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
		log_amx("[%s] event=LAGCOMP_SAMPLER_OK map=%s sid=%s lc=%d lw=%d",
			PLUGIN_NAME, map, gs_logauthid, flags & 1, (flags >> 1) & 1)
	}

	if (flags != LAGCOMP_BOTH_ON)
		fn_lagcomp_log(id, "LAGCOMP_OFF", flags, LAGCOMP_UNKNOWN)
}

stock fn_lagcomp_log(id, const event[], flags, prev) {
	get_user_name(id, gs_logname, charsmax(gs_logname))
	get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
	get_user_ip(id, gs_logip, charsmax(gs_logip), 1)

	if (prev == LAGCOMP_UNKNOWN) {
		log_amx("[%s] event=%s sid=%s name=%s ip=%s lc=%d lw=%d",
			PLUGIN_NAME, event, gs_logauthid, gs_logname, gs_logip,
			flags & 1, (flags >> 1) & 1)
	}
	else {
		log_amx("[%s] event=%s sid=%s name=%s ip=%s lc=%d lw=%d prev_lc=%d prev_lw=%d",
			PLUGIN_NAME, event, gs_logauthid, gs_logname, gs_logip,
			flags & 1, (flags >> 1) & 1, prev & 1, (prev >> 1) & 1)
	}
}

// ============================================================================
// NETCODE OBSERVATION (v7.34/7.35) — log-only, enforces nothing.
//   * rate / cl_updaterate sampled from userinfo at settle, changes logged
//   * ex_interp vs 1/cl_updaterate pairing, fed by the existing query rotation
//   * cl_cmdbackup queried once, outside gs_cvars
// ============================================================================

// Reads the two netcode keys the engine parses out of userinfo. These are the
// values the client REQUESTS: the engine clamps rate into MIN_RATE/MAX_RATE and
// floors cl_updaterate at 10 before they become cl->netchan.rate and
// cl->next_messageinterval, so a logged value is the request, not the grant.
// Returns false when a key is ABSENT -- str_to_num("") is 0, and
// a 0 here would read as a real and alarming value rather than "not supplied".
// ex_interp is deliberately not read here: it is NOT a transmitted userinfo
// field (engine info.cpp g_info_important_fields), so get_user_info returns
// empty for it on every player.
// One answered net cvar. Logs when the five are first complete and on every later change.
stock fn_netsnap_note(id, cvar_index, const s_VALUE[]) {
	if (gi_netSnapFirst < 0)
		return
	new k = cvar_index - gi_netSnapFirst
	if (k < 0 || k >= NETSNAP_COUNT)
		return
	new bit = 1 << k
	// Compare what is stored: a longer value never equals its truncated copy,
	// so comparing the full string logged a "change" on every poll.
	new v[NETSNAP_LEN]
	copy(v, charsmax(v), s_VALUE)
	if ((gi_netSnapKnown[id] & bit) && equal(gs_netSnap[id][k], v))
		return
	copy(gs_netSnap[id][k], NETSNAP_LEN - 1, v)
	new bool:wasComplete = (gi_netSnapKnown[id] == NETSNAP_ALL)
	gi_netSnapKnown[id] |= bit
	if (gi_netSnapKnown[id] == NETSNAP_ALL)
		fn_netsnap_log(id, wasComplete ? "change" : "first")
}

stock fn_netsnap_log(id, const why[]) {
	// lc/lw ride along from the lag-comp sample; -1 until that sample has run.
	new lc = -1, lw = -1
	if (gi_lagcompState[id] != LAGCOMP_UNKNOWN) {
		lc = gi_lagcompState[id] & 1
		lw = (gi_lagcompState[id] >> 1) & 1
	}
	new detail[192]
	formatex(detail, charsmax(detail),
		"match=%s half=%d why=%s updaterate=%s cmdrate=%s rate=%s interp=%s fps_max=%s lc=%d lw=%d",
		gs_netMatchId[0] ? gs_netMatchId : "-", gi_netHalf, why,
		gs_netSnap[id][0], gs_netSnap[id][1], gs_netSnap[id][2], gs_netSnap[id][3], gs_netSnap[id][4],
		lc, lw)
	fn_netobs_log(id, "NETOBS_SNAPSHOT", detail)
}

// Every player whose five are known, at a match boundary.
stock fn_netsnap_boundary(const why[]) {
	for (new id = 1; id <= MAX_PLAYERS; id++) {
		if (!is_user_connected(id) || is_user_bot(id) || is_user_hltv(id))
			continue
		if (gi_netSnapKnown[id] == NETSNAP_ALL)
			fn_netsnap_log(id, why)
	}
}

// KTPMatchHandler forwards. half: 1, 2, 101+ for OT rounds.
public ktp_match_start(const matchId[], const map[], MatchType:matchType, half) {
	copy(gs_netMatchId, charsmax(gs_netMatchId), matchId)
	gi_netHalf = half
	gb_netHalfLive = true
	// Closes whatever the engine accumulated before live -- warmup, or the
	// previous half's tail -- under its own label, so the half starts clean.
	server_cmd("ktp_net_flush %s prelive", matchId)
	// The engine files a disconnect under the last flush's label; without this the first
	// 10 s of the half read as prelive. An engine without the command ignores it.
	server_cmd("ktp_net_label %s %d", matchId, half)
	fn_netsnap_boundary("start")
	// Minute slices for the live half. The half-end flush closes the last partial minute.
	// A map change drops the task with the plugin, and the next half's start re-arms it.
	remove_task(TASK_NETFLUSH_MINUTE)
	set_task(NETFLUSH_MINUTE_SECS, "fn_netflush_minute", TASK_NETFLUSH_MINUTE, _, _, "b")
	fn_requery_takesshots()
}

// KTPMatchHandler sets ktp_match_competitive just before this forward, and
// hud_takesshots is exempt until then; the standard rotation could take most of
// a full cycle to reach it again.
stock fn_requery_takesshots() {
	new tier = gb_isPriorityCvar[HUD_TAKESSHOTS_INDEX] ? TIER_PRIORITY : TIER_STANDARD
	for (new id = 1; id <= MAX_PLAYERS; id++) {
		if (!is_user_connected(id) || is_user_bot(id) || is_user_hltv(id))
			continue
		if (gb_StopChecking[id] || !gb_FirstCheckComplete[id])
			continue
		query_client_cvar(id, gs_cvars[HUD_TAKESSHOTS_INDEX], "fn_querycvar")
		fn_note_query_sent(id)
		fn_note_tier_query(id, tier)
	}
}

public fn_netflush_minute() {
	if (gs_netMatchId[0] == EOS) {
		remove_task(TASK_NETFLUSH_MINUTE)
		return
	}
	server_cmd("ktp_net_flush %s %d", gs_netMatchId, gi_netHalf)
}

public ktp_half_end(const matchId[], const map[], MatchType:matchType, half, team1Score, team2Score) {
	remove_task(TASK_NETFLUSH_MINUTE)
	gb_netHalfLive = false
	server_cmd("ktp_net_flush %s %d", matchId, half)
	server_cmd("ktp_net_label - -")
	fn_netsnap_boundary("half_end")
	// Halftime is not half 1; snapshot lines until the next start carry half=0.
	gi_netHalf = 0
}

// Also fired from the next map's plugin_cfg for a half that ended across a level change;
// the slice since then is not that half's play, so only a live half is flushed.
public ktp_match_end(const matchId[], const map[], MatchType:matchType, team1Score, team2Score) {
	remove_task(TASK_NETFLUSH_MINUTE)
	if (gb_netHalfLive) {
		gb_netHalfLive = false
		server_cmd("ktp_net_flush %s %d", matchId, gi_netHalf)
		server_cmd("ktp_net_label - -")
	}
	fn_netsnap_boundary("match_end")
	gs_netMatchId[0] = 0
	gi_netHalf = 0
}

// Any abort reason (.forcereset, a 2nd-half .cancel, an abandoned half or OT round): no ktp_match_end follows.
// Flush only if a live half was being sliced; otherwise half_end already closed it, and
// a flush now would file the non-match play since then under that half.
public ktp_match_aborted(const matchId[], const map[], MatchType:matchType, const reason[]) {
	remove_task(TASK_NETFLUSH_MINUTE)
	if (gb_netHalfLive) {
		gb_netHalfLive = false
		server_cmd("ktp_net_flush %s %d", matchId, gi_netHalf)
		server_cmd("ktp_net_label - -")
	}
	fn_netsnap_boundary("aborted")
	gs_netMatchId[0] = 0
	gi_netHalf = 0
}

stock bool:fn_netobs_read(id, &rate, &updaterate) {
	new buf[16]

	get_user_info(id, "rate", buf, charsmax(buf))
	if (buf[0] == EOS)
		return false
	rate = str_to_num(buf)

	get_user_info(id, "cl_updaterate", buf, charsmax(buf))
	if (buf[0] == EOS)
		return false
	updaterate = str_to_num(buf)

	return true
}

stock fn_netobs_log(id, const event[], const detail[]) {
	get_user_name(id, gs_logname, charsmax(gs_logname))
	get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
	get_user_ip(id, gs_logip, charsmax(gs_logip), 1)

	log_amx("[%s] event=%s sid=%s name=%s ip=%s %s",
		PLUGIN_NAME, event, gs_logauthid, gs_logname, gs_logip, detail)
}

// Reads an engine rate-clamp cvar. Returns 0.0 both when the cvar is genuinely
// 0 and when it cannot be resolved -- the engine already treats 0.0 as "this
// side does not clamp", so the unresolvable case degrades to the pre-7.37
// unclamped comparison instead of erroring on a null pcvar.
stock Float:fn_netobs_serverrate(&pointer, const name[]) {
	if (!pointer)
		pointer = get_cvar_pointer(name)
	return pointer ? get_pcvar_float(pointer) : 0.0
}

// What the ENGINE will actually send this client, which is not 1/cl_updaterate.
// SV_ExtractFromUserinfo floors a sub-10 request to a 0.1s interval, then
// SV_CheckUpdateRate clamps into [1/sv_maxupdaterate, 1/sv_minupdaterate],
// skipping either bound whose cvar is 0.0 and repairing a nonzero-but-tiny one
// to 30.0 / 1.0 first. Inside the enforced 100-120 band requested and effective
// coincide, which is why the headline case read correctly while the case worth
// catching did not: cl_updaterate 200 with ex_interp 0.006 is served every
// 0.00833s on a 120-cap server, so it IS under a packet -- comparing against
// the requested 0.005 said it was fine. The down-clamp matters just as much:
// sv_minupdaterate is 90 fleet-wide, so a client at cl_updaterate 20 is served
// every 1/90s, not the 0.05s it asked for, and judging it against 0.05 called
// a healthy ex_interp low.
stock Float:fn_netobs_effective_interval(updaterate) {
	new Float:interval = (updaterate >= 10) ? (1.0 / float(updaterate)) : 0.1

	new Float:maxur = fn_netobs_serverrate(gp_cvar_sv_maxupdaterate, "sv_maxupdaterate")
	if (maxur != 0.0 && maxur <= 0.001)
		maxur = 30.0
	new Float:minur = fn_netobs_serverrate(gp_cvar_sv_minupdaterate, "sv_minupdaterate")
	if (minur != 0.0 && minur <= 0.001)
		minur = 1.0

	if (maxur != 0.0 && interval < 1.0 / maxur)
		interval = 1.0 / maxur
	if (minur != 0.0 && interval > 1.0 / minur)
		interval = 1.0 / minur

	// SV_CheckUpdateRate's `*rate == 0.0 -> 0.05` branch is unreachable from
	// here: both arms above are strictly positive.
	return interval
}

// ex_interp under one packet interval leaves the client with no newer snapshot
// to interpolate toward. Both cvars are enforced independently; with the
// ex_interp floor at 1/100 (one packet at cl_updaterate's floor) an in-band
// pair can no longer be LOW, so from 7.38 this fires only for a client between
// arrival and correction. Nothing else in the plugin compares two cvars, so
// this is the only place the pairing is visible.
stock fn_netobs_eval_interp(id) {
	if (!gb_netInterpSeen[id] || !gb_netobsSampled[id])
		return

	new updaterate = gi_netUpdaterate[id]
	if (updaterate <= 0 || gf_netInterp[id] <= 0.0)
		return

	new Float:need = fn_netobs_effective_interval(updaterate)
	new bool:low = (gf_netInterp[id] < need - INTERP_EPSILON)

	// ex_interp rides the priority rotation, so only TRANSITIONS log --
	// otherwise one mis-set client writes ~13 lines a minute, forever.
	if (low == gb_netInterpWarned[id])
		return
	gb_netInterpWarned[id] = low

	// %.6f, not %.4f: INTERP_EPSILON is 1e-6, so a shortfall this check now
	// catches can be smaller than 4dp resolves -- printing it would put two
	// identical numbers either side of a LOW verdict.
	new detail[112]
	formatex(detail, charsmax(detail), "ex_interp=%.6f cl_updaterate=%d need=%.6f",
		gf_netInterp[id], updaterate, need)
	fn_netobs_log(id, low ? "NETOBS_INTERP_LOW" : "NETOBS_INTERP_OK", detail)
}

// Called from fn_checkaltallowed, which every range cvar already funnels through
// on both the initial sweep and the rotation -- so this costs no extra query.
stock fn_netobs_note_interp(id, Float:interp) {
	gf_netInterp[id] = interp
	gb_netInterpSeen[id] = true
	fn_netobs_eval_interp(id)
}

// Separate from fn_querycvar on purpose: these cvars are not in the enforcement
// trie, and routing them through the enforcement callback would put non-enforced
// values on the path that validates and corrects.
public fn_observecvar(id, const s_CVARNAME[], const s_VALUE[]) {
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || gb_StopChecking[id])
		return

	// The client_cvar_changed forward fires next for this same response; the mark
	// keeps its bookkeeping consistent with the enforcement path.
	gb_queryJustHandled[id] = true

	new detail[80]
	formatex(detail, charsmax(detail), "cvar=%s value=%s", s_CVARNAME, s_VALUE)
	fn_netobs_log(id, "NETOBS_CVAR", detail)
}

// One-shot at settle. Deliberately NOT counted by fn_note_query_sent: the
// silent-client tripwire must stay keyed on enforcement queries, or an
// unanswered observation would contribute to a kick decision.
stock fn_netobs_query_observed(id) {
	// Same guard fn_loopquery carries. Bots never arm this path themselves --
	// but client_putinserver's bot return also skips remove_task(), so a bot
	// inheriting a slot can still run the previous occupant's pending task.
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || is_user_bot(id) || is_user_hltv(id))
		return

	for (new i = 0; i < OBSERVE_CVARS_COUNT; i++)
		query_client_cvar(id, gs_observe_cvars[i], "fn_observecvar")
}

// One-shot at monitoring start, same settle point as the lag-comp sample. The
// heartbeat exists for the same reason that one does: silence from an
// exceptions-only check is indistinguishable from silence from a broken check.
stock fn_netobs_sample(id) {
	new rate, updaterate
	if (!fn_netobs_read(id, rate, updaterate))
		return

	gi_netRate[id] = rate
	gi_netUpdaterate[id] = updaterate
	gb_netobsSampled[id] = true
	// updaterate is now known; an ex_interp seen before this point can be judged
	fn_netobs_eval_interp(id)

	if (!gb_netobsHeartbeatDone) {
		gb_netobsHeartbeatDone = true
		new map[32]
		get_mapname(map, charsmax(map))
		get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
		log_amx("[%s] event=NETOBS_SAMPLER_OK map=%s sid=%s rate=%d updaterate=%d",
			PLUGIN_NAME, map, gs_logauthid, rate, updaterate)
	}
}

// Fires on every userinfo edit — name changes are the common case. This forward
// must make ZERO get_user_info() reads: cores without KTPAMXX#84 hold a raw
// pointer to the player's name inside KTP-ReHLDS's 4-slot rotating info-value
// buffer across the forward, and every found read — counted across ALL plugins
// per event; admin.sma reads name first — advances the rotation. At four the
// name slot is recycled and the cached name becomes another key's value
// (players named "100000"). #84 copies the name before the forward, but this
// plugin cannot know which core it runs on, and the budget stays shared with
// every other plugin. So: mark the slot dirty; the priority rotation reads
// outside the forward. Unsampled players (loading, bots, HLTV) stay at
// LAGCOMP_UNKNOWN and return early — both guards are cached state, not reads.
public client_infochanged(id) {
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id) || gb_StopChecking[id])
		return
	if (gi_lagcompState[id] == LAGCOMP_UNKNOWN)
		return

	gb_infoDirty[id] = true
}

// Deferred body of client_infochanged, called from fn_check_priority_cvars —
// an already-repeating task, so no new one-shot exists for the extension-mode
// activation clear to wipe; the dirty flag persists until a tick consumes it.
// Compare against the cached state so only a real flip logs. Edits inside one
// 0.3s tick coalesce: the read sees current userinfo, so a value that flips
// and reverts within a tick logs nothing — the persisting transition is the
// signal. Runs under the rotation's own is_user_connected/StopChecking gate,
// and a slot recycled before the tick has the flag cleared at putinserver, so
// a sample can never cross players.
stock fn_infochanged_process(id) {
	if (!gb_infoDirty[id])
		return
	gb_infoDirty[id] = false

	new flags = fn_lagcomp_read(id)
	if (flags != gi_lagcompState[id]) {
		new prev = gi_lagcompState[id]
		gi_lagcompState[id] = flags
		// A flip back to 1/1 logs too — the transition is the signal
		fn_lagcomp_log(id, "LAGCOMP_CHANGED", flags, prev)
	}

	// Netcode keys ride the same path: a mid-session rate/updaterate edit is
	// exactly what the query rotation would take up to a full cycle to notice.
	// Retry rather than return -- a read that failed at settle would otherwise
	// disable this slot for the whole session, silently.
	if (!gb_netobsSampled[id]) {
		fn_netobs_sample(id)
		return
	}

	new rate, updaterate
	if (!fn_netobs_read(id, rate, updaterate))
		return
	if (rate == gi_netRate[id] && updaterate == gi_netUpdaterate[id])
		return

	new detail[128]
	formatex(detail, charsmax(detail),
		"rate=%d updaterate=%d prev_rate=%d prev_updaterate=%d",
		rate, updaterate, gi_netRate[id], gi_netUpdaterate[id])
	gi_netRate[id] = rate
	gi_netUpdaterate[id] = updaterate
	fn_netobs_log(id, "NETOBS_CHANGED", detail)

	// updaterate moved, so the pairing verdict may have flipped
	fn_netobs_eval_interp(id)
}

// ============================================================================
// CVAR VALIDATION FUNCTIONS
// ============================================================================

// Plain decimal only: [-]digits[.digits] or [-].digits. glibc atof also reads nan,
// inf, hex and exponents, and the client's runtime may read them differently.
stock bool:fn_client_value(const s[], &Float:v) {
	if (equal(s, CVAR_ABSENT_REPLY)) {
		v = 0.0
		return true
	}
	new i = 0, digits = 0, bool:dot = false
	if (s[i] == '-')
		i++
	for (; s[i] != EOS; i++) {
		if (i >= CLIENT_VALUE_MAX_LEN)
			return false
		if (s[i] >= '0' && s[i] <= '9')
			digits++
		else if (s[i] == '.' && !dot)
			dot = true
		else
			return false
	}
	if (!digits)
		return false
	v = floatstr(s)
	return true
}

// An unreadable value is chosen, never inherited, so a range cvar goes to its
// ceiling: that path blocks after MAX_ENFORCE_ATTEMPTS, ex_interp included.
stock fn_reject_client_value(id, cvar_index, const s_VALUE[]) {
	new raw[RAW_ANSWER_LEN]
	fn_printable_answer(s_VALUE, raw, charsmax(raw))
	defer_enforcement(id, cvar_index, 0.0, cvar_index >= MIN_MAX_CVAR_START, raw)
}

// The client's text, safe between quotes in the log, in an embed code span, and in chat,
// where the client reads the whole message as a format string.
stock fn_printable_answer(const s[], out[], maxlen) {
	if (s[0] == EOS) {
		copy(out, maxlen, "(empty)")
		return
	}
	new i = 0
	for (; i < maxlen && s[i] != EOS; i++) {
		// 34, 37, 92 and 96: double quote, percent, backslash, backtick
		if (s[i] < ' ' || s[i] > '~' || s[i] == 34 || s[i] == 37 || s[i] == 92 || s[i] == 96)
			out[i] = '?'
		else
			out[i] = s[i]
	}
	out[i] = EOS
	if (s[i] != EOS)
		copy(out[maxlen - 3], 3, "...")
}

// Exact, with no tolerance: a correction is the table's own string, and the same string
// parses to the same float, as do the padded forms a client writes back.
public fn_checkvalues(id, cvar_index, const s_CVARNAME[], Float: valueFromPlayer, Float: calFloatValue, const s_VALUE[], const s_CALVALUE[]) {
	new bool: isInvalid = false

	if (cvar_index == M_PITCH_INDEX) {
		if (!(valueFromPlayer == calFloatValue || valueFromPlayer == -calFloatValue ||
			  equal(s_VALUE, inverse_p) || equal(s_VALUE, s_CALVALUE))) {
			isInvalid = true
		}
	}
	else {
		if (!(valueFromPlayer == calFloatValue || equal(s_VALUE, s_CALVALUE))) {
			isInvalid = true
		}
	}

	if (isInvalid) {
		// As text: a value close to the rule would print rounded, as if it were equal.
		new raw[RAW_ANSWER_LEN]
		fn_printable_answer(s_VALUE, raw, charsmax(raw))
		defer_enforcement(id, cvar_index, valueFromPlayer, false, raw)
	} else {
		// Cvar is valid - reset enforcement tracking for this cvar
		fn_reset_enforce_tracking(id, cvar_index)
	}
}

public fn_checkaltallowed(id, cvar_index, const s_CVARNAME[], Float: valueFromPlayer, Float: calFloatValue, Float: altFloatValue, const s_VALUE[], const s_CALVALUE[]) {
	// Observation only -- never gates or alters the enforcement below.
	if (cvar_index == gi_exInterpIdx)
		fn_netobs_note_interp(id, valueFromPlayer)

	if (valueFromPlayer < calFloatValue) {
		// Below minimum — correct to minimum
		defer_enforcement(id, cvar_index, valueFromPlayer, false)
	} else if (valueFromPlayer > altFloatValue) {
		// Above maximum — correct to maximum
		defer_enforcement(id, cvar_index, valueFromPlayer, true)
	} else {
		// Cvar is valid - reset enforcement tracking for this cvar
		fn_reset_enforce_tracking(id, cvar_index)
	}
}

/**
 * Defer cvar enforcement to next frame via set_task(0.0)
 * Moves expensive work (get_user_*, log_amx, client_print broadcast) out of the
 * clc_cvarvalue2 opcode handler to prevent 160-185ms server frame freezes.
 */
stock defer_enforcement(id, cvar_index, Float:valueFromPlayer, bool:ceiling, const raw[] = "") {
	// Set pending bit for this cvar index
	if (cvar_index < 32)
		g_deferPending[id] |= (1 << cvar_index)
	else
		g_deferPendingHi[id] |= (1 << (cvar_index - 32))

	// Store per-cvar data
	g_deferValue[id][cvar_index] = valueFromPlayer
	copy(g_deferRaw[id][cvar_index], RAW_ANSWER_LEN - 1, raw)
	if (cvar_index >= MIN_MAX_CVAR_START) {
		new bit = 1 << (cvar_index - MIN_MAX_CVAR_START)
		if (ceiling)
			g_deferCeiling[id] |= bit
		else
			g_deferCeiling[id] &= ~bit
	}
	// Schedule for next frame (only if not already scheduled)
	if (!task_exists(id + TASK_DEFER_ENFORCE))
		set_task(0.0, "task_deferred_enforce", id + TASK_DEFER_ENFORCE)
}

public task_deferred_enforce(taskid) {
	new id = taskid - TASK_DEFER_ENFORCE
	if (id < 1 || id > MAX_PLAYERS || !is_user_connected(id))
		return

	// Process all pending cvar violations for this player
	for (new idx = 0; idx < TOTAL_CVARS; idx++) {
		new pending
		if (idx < 32)
			pending = g_deferPending[id] & (1 << idx)
		else
			pending = g_deferPendingHi[id] & (1 << (idx - 32))

		if (!pending)
			continue

		new bool:ceiling = false
		if (idx >= MIN_MAX_CVAR_START)
			ceiling = (g_deferCeiling[id] & (1 << (idx - MIN_MAX_CVAR_START))) != 0
		fn_enforce_cvar(id, idx, gs_cvars[idx], g_deferValue[id][idx], g_deferRaw[id][idx], ceiling)
	}

	g_deferPending[id] = 0
	g_deferPendingHi[id] = 0
	g_deferCeiling[id] = 0
}

// Reset enforcement tracking when cvar becomes valid
stock fn_reset_enforce_tracking(id, cvar_index) {
	if (gi_enforce_attempts[id][cvar_index] > 0) {
		gi_enforce_attempts[id][cvar_index] = 0
		gb_filterstuff_warned[id][cvar_index] = false
	}
}

// hud_takesshots is only enforced in competitive matches.
// ktp_match_competitive is set by KTPMatchHandler: 1 = .ktp/.ktpOT, 0 = casual modes
stock bool:fn_takesshots_exempt(cvar_index) {
	if (cvar_index != HUD_TAKESSHOTS_INDEX)
		return false
	// Re-cache pointer if not found at init (KTPMatchHandler may load after us)
	if (!gp_cvar_match_competitive)
		gp_cvar_match_competitive = get_cvar_pointer("ktp_match_competitive")
	return gp_cvar_match_competitive && get_pcvar_num(gp_cvar_match_competitive) == 0
}

// ktp_cvar_get_blocked(id, cvar[], cvarLen, required[], requiredLen): count of
// enforced cvars still blocked, first one's name and value to type in the buffers.
// A hand fix clears on that cvar's next in-range answer.
public _native_get_blocked(plugin, params) {
	new id = get_param(1)
	if (id < 1 || id > MAX_PLAYERS || !gb_hasViolations[id] || !is_user_connected(id)
		|| is_user_bot(id) || is_user_hltv(id))
		return 0

	new count = 0
	for (new i = 0; i < TOTAL_CVARS; i++) {
		if (!gb_filterstuff_warned[id][i] || fn_takesshots_exempt(i))
			continue
		if (count++ == 0) {
			set_string(2, gs_cvars[i], get_param(3))
			set_string(4, gs_blockedRequired[id][i], get_param(5))
		}
	}
	return count
}

// ============================================================================
// ENFORCEMENT & PUNISHMENT
// ============================================================================

stock fn_enforce_cvar(id, cvar_index, const s_CVARNAME[], Float: valueFromPlayer, const raw[], bool:ceiling) {
	if (gb_StopChecking[id])
		return PLUGIN_CONTINUE

	// The correction is the bound's own table string, never a formatted float.
	// AMXX's %f truncates instead of rounding, so 0.01 went out as "0.009", the
	// client re-reported 0.009, 0.009 < 0.01, and after MAX_ENFORCE_ATTEMPTS the
	// player was announced as blocking the value this plugin had just given them.
	// Identical strings parse to identical floats, so the compares in
	// fn_checkvalues / fn_checkaltallowed are exact without any tolerance. The
	// same string goes into every message that tells the player what to type.
	new required[CORRECTION_LEN]
	if (cvar_index == M_PITCH_INDEX && valueFromPlayer < 0.0)
		copy(required, charsmax(required), inverse_p)
	else if (ceiling && cvar_index >= MIN_MAX_CVAR_START)
		copy(required, charsmax(required), gs_altvalues[cvar_index - MIN_MAX_CVAR_START])
	else
		copy(required, charsmax(required), gs_calvalues[cvar_index])

	// Skip hud_takesshots enforcement for non-competitive matches (12man, scrim, draft)
	if (fn_takesshots_exempt(cvar_index))
		return PLUGIN_CONTINUE

	// Increment enforcement attempt counter
	gi_enforce_attempts[id][cvar_index]++
	gb_hasViolations[id] = true

	// Get player info (needed for both warning and normal enforcement)
	get_user_name(id, gs_logname, charsmax(gs_logname))
	get_user_authid(id, gs_logauthid, charsmax(gs_logauthid))
	get_user_ip(id, gs_logip, charsmax(gs_logip), 1)

	if (gs_logname[0] == 0 || gs_logauthid[0] == 0) {
		log_amx("[%s] WARNING: Player %d disconnected before logging violation", PLUGIN_NAME, id)
		return PLUGIN_CONTINUE
	}

	new current[RAW_ANSWER_LEN]
	if (raw[0] != EOS)
		copy(current, charsmax(current), raw)
	else
		formatex(current, charsmax(current), "%.6f", valueFromPlayer)

	// The log lines below can only show a refused answer as 0. Quiet once blocked, as they are.
	new Float:readable
	if (raw[0] != EOS && !fn_client_value(raw, readable) && !gb_filterstuff_warned[id][cvar_index]) {
		log_amx("[%s] event=CVAR_ANSWER_REJECTED sid=%s name=%s ip=%s cvar=%s raw=^"%s^"",
			PLUGIN_NAME, gs_logauthid, gs_logname, gs_logip, s_CVARNAME, raw)
	}

	// ex_interp UNDER its floor is corrected and continues -- it is the one
	// violation that never becomes a block. 0.009 was this cvar's own floor
	// until 7.38, so the population still holding it is large and was never
	// warned, and gb_filterstuff_warned is exactly what ktp_cvar_get_blocked
	// reports and KTPMatchHandler refuses .ready on. Every other cvar still
	// blocks at MAX_ENFORCE_ATTEMPTS, and so does ex_interp OVER its ceiling:
	// that value is chosen, not inherited.
	if (cvar_index == gi_exInterpIdx && !ceiling
		&& gi_enforce_attempts[id][cvar_index] >= MAX_ENFORCE_ATTEMPTS) {
		// == MAX, not >=: the counter rises on every attempt and only an
		// in-range answer clears it, so this says it once per streak without a
		// second flag -- and a new per-player flag owes a clear in BOTH
		// client_putinserver and client_disconnected. The cost of equality is
		// that the disconnect-mid-enforcement return above can spend the
		// attempt that would have been MAX, and then nothing is ever logged.
		if (gi_enforce_attempts[id][cvar_index] == MAX_ENFORCE_ATTEMPTS) {
			client_print(id, print_chat, "[KTP] Your %s is below the minimum and corrections are not reaching your client.", s_CVARNAME)
			client_print(id, print_chat, "[KTP] In console type: cl_filterstuffcmd 0; %s %s", s_CVARNAME, required)
			client_print(id, print_console, "KTP: %s is %.6f, below the enforced minimum of %s.", s_CVARNAME, valueFromPlayer, required)
			client_print(id, print_console, "KTP: corrections are not reaching your client. Type: cl_filterstuffcmd 0; %s %s", s_CVARNAME, required)
			log_amx("[%s] INTERP_UNCORRECTED: %s <%s> (%s) - %s stuck at %.6f (required %s) after %d attempts, not blocking",
				PLUGIN_NAME, gs_logname, gs_logauthid, gs_logip, s_CVARNAME, valueFromPlayer, required, gi_enforce_attempts[id][cvar_index])
		}
		// Same anti-spam stop as the blocked path: three corrections the client
		// did not take are not made truer by a fourth every rotation.
		return PLUGIN_CONTINUE
	}

	// Check if enforcement is being blocked (likely cl_filterstuffcmd 1)
	if (gi_enforce_attempts[id][cvar_index] >= MAX_ENFORCE_ATTEMPTS) {
		// Only show warning once per cvar until player fixes it
		if (!gb_filterstuff_warned[id][cvar_index]) {
			gb_filterstuff_warned[id][cvar_index] = true
			copy(gs_blockedRequired[id][cvar_index], CORRECTION_LEN - 1, required)

			// Send warning to the player
			client_print(id, print_chat, "")
			client_print(id, print_chat, "[KTP] ========== CVAR ENFORCEMENT BLOCKED ==========")
			client_print(id, print_chat, "[KTP] You need to set cl_filterstuffcmd to 0")
			client_print(id, print_chat, "[KTP] You are in violation of: %s (current: %s, required: %s)", s_CVARNAME, current, required)
			// Once blocked this plugin stops re-sending, so cl_filterstuffcmd 0 alone
			// leaves the value wrong: the player has to type the cvar as well.
			client_print(id, print_chat, "[KTP] In console type: cl_filterstuffcmd 0; %s %s", s_CVARNAME, required)
			client_print(id, print_chat, "[KTP] Until it is fixed, the match plugin refuses your .ready.")
			client_print(id, print_chat, "[KTP] ================================================")
			client_print(id, print_chat, "")

			// Also show in console with more detail
			client_print(id, print_console, "")
			client_print(id, print_console, "========== KTP CVAR ENFORCEMENT BLOCKED ==========")
			client_print(id, print_console, "Your client is blocking server cvar corrections.")
			client_print(id, print_console, "This is typically caused by cl_filterstuffcmd 1")
			client_print(id, print_console, "")
			client_print(id, print_console, "VIOLATION: %s", s_CVARNAME)
			client_print(id, print_console, "  Your value:    %s", current)
			client_print(id, print_console, "  Required:      %s", required)
			client_print(id, print_console, "")
			client_print(id, print_console, "TO FIX: Type in console:")
			client_print(id, print_console, "  cl_filterstuffcmd 0")
			client_print(id, print_console, "  %s %s", s_CVARNAME, required)
			client_print(id, print_console, "")
			client_print(id, print_console, "Until this is resolved, you cannot .ready for a match.")
			client_print(id, print_console, "==================================================")
			client_print(id, print_console, "")

			// %.6f: AMXX's %f truncates, and at %.2f a player stuck at 0.008999 logged as 0.00.
			log_amx("[%s] FILTERSTUFF_BLOCKED: %s <%s> (%s) - %s stuck at %.6f (required %s) after %d attempts",
				PLUGIN_NAME, gs_logname, gs_logauthid, gs_logip, s_CVARNAME, valueFromPlayer, required, gi_enforce_attempts[id][cvar_index])

			// Announce to all players that this player is blocked
			client_print(0, print_chat, "[%s] %s has blocked cvar enforcement (%s) - cannot ready for a match until fixed", PLUGIN_NAME, gs_logname, s_CVARNAME)
		}
		// Don't spam - just silently skip further enforcement attempts
		return PLUGIN_CONTINUE
	}

	// Force correct value on client -- the table string, verbatim
	client_cmd(id, "%s %s", s_CVARNAME, required)

	// Log violation
	log_amx("%L", LANG_SERVER, "FCOS_LANG_LOG_ENTRY", gs_logauthid, gs_logname, gs_logip, s_CVARNAME, valueFromPlayer, required)

	// Announce to all players (integer format for the player's value on large cvars like rate/cmdrate)
	if (raw[0] != EOS) {
		new shown[CHAT_ANSWER_LEN]
		fn_printable_answer(raw, shown, charsmax(shown))
		client_print(0, print_chat, "[%s] %s had invalid %s (%s) - corrected to %s", PLUGIN_NAME, gs_logname, s_CVARNAME, shown, required)
	}
	else if (gf_calvalues[cvar_index] >= 100.0)
		client_print(0, print_chat, "[%s] %s had invalid %s (%d) - corrected to %s", PLUGIN_NAME, gs_logname, s_CVARNAME, floatround(valueFromPlayer, floatround_floor), required)
	else
		client_print(0, print_chat, "[%s] %s had invalid %s (%.3f) - corrected to %s", PLUGIN_NAME, gs_logname, s_CVARNAME, valueFromPlayer, required)

	// Buffer violation for grouped Discord notification
	// Gated on ktp_cvar_discord (default 1) and the shared Discord config
	if (get_pcvar_num(gp_cvar_discord) && ktp_discord_is_enabled()) {
		buffer_discord_violation(id, s_CVARNAME, valueFromPlayer, raw, required)
	}

	return PLUGIN_CONTINUE
}

// ============================================================================
// DISCORD NOTIFICATION BUFFERING
// ============================================================================

/**
 * Buffer a cvar violation for grouped Discord notification
 * Groups multiple violations per player into a single embed
 * Tracks repeat violations with count
 */
stock buffer_discord_violation(id, const cvar_name[], Float:player_value, const raw[], const corrected_value[]) {
	// Slot reused inside the 5s batch window (disconnect + new connect on the
	// same slot): the buffer still holds the previous occupant's violations under
	// their authid. Flush that batch under its own identity before starting fresh
	// (v7.27 SteamID-keyed detection, the FileChecker 2.6 pattern).
	if (g_discordViolationCount[id] > 0 && !equal(g_discordPlayerAuthid[id], gs_logauthid)) {
		flush_discord_violations(id)
	}

	// New batch for this slot: pin identity.
	if (g_discordViolationCount[id] == 0) {
		copy(g_discordPlayerAuthid[id], DISCORD_AUTHID_LEN - 1, gs_logauthid)
	}

	// CV-02: refresh name/IP on every violation, not just when the batch opens —
	// a mid-window rename would otherwise show a stale name in the embed. These
	// are already fetched fresh into gs_logname/gs_logip by fn_enforce_cvar right
	// before this call, so it's a copy, not a new lookup.
	copy(g_discordPlayerName[id], DISCORD_NAME_LEN - 1, gs_logname)
	copy(g_discordPlayerIp[id], DISCORD_IP_LEN - 1, gs_logip)

	// Check if this cvar is already in the buffer (repeat violation)
	new cvar_index = -1
	for (new i = 0; i < g_discordViolationCount[id]; i++) {
		if (equal(g_discordCvarNames[id][i], cvar_name)) {
			cvar_index = i
			break
		}
	}

	if (cvar_index >= 0) {
		// Existing cvar - increment count and update values
		g_discordCvarCounts[id][cvar_index]++
		g_discordCvarValues[id][cvar_index] = player_value
		copy(g_discordCvarRaw[id][cvar_index], RAW_ANSWER_LEN - 1, raw)
		copy(g_discordCvarCorrected[id][cvar_index], CORRECTION_LEN - 1, corrected_value)
	} else if (g_discordViolationCount[id] < MAX_CVAR_VIOLATIONS) {
		// New cvar - add to buffer
		new n = g_discordViolationCount[id]
		copy(g_discordCvarNames[id][n], MAX_CVAR_NAME_LEN - 1, cvar_name)
		g_discordCvarValues[id][n] = player_value
		copy(g_discordCvarRaw[id][n], RAW_ANSWER_LEN - 1, raw)
		copy(g_discordCvarCorrected[id][n], CORRECTION_LEN - 1, corrected_value)
		g_discordCvarCounts[id][n] = 1
		g_discordViolationCount[id]++
	}

	// Schedule Discord send with per-player task ID (reset timer on each new violation)
	remove_task(id + TASK_DISCORD_SEND)
	g_discordPending[id] = true
	set_task(DISCORD_DELAY, "send_discord_violations", id + TASK_DISCORD_SEND)
}

/**
 * Task callback: flush this player's buffered violations as one grouped embed.
 * taskid is the slot offset by TASK_DISCORD_SEND.
 */
public send_discord_violations(taskid) {
	flush_discord_violations(taskid - TASK_DISCORD_SEND)
}

/**
 * Build + send one player's buffered violations as a single grouped Discord embed,
 * then clear that player's buffer. Safe to call directly (slot reuse / disconnect
 * flush) or via the task callback.
 */
flush_discord_violations(id) {
	if (id < 1 || id > MAX_PLAYERS)
		return

	remove_task(id + TASK_DISCORD_SEND)
	g_discordPending[id] = false

	if (g_discordViolationCount[id] == 0)
		return

	// Build description with all cvars
	new description[2048], name[ESCAPED_NAME_LEN]
	new pos = 0
	escape_markdown(g_discordPlayerName[id], name, charsmax(name))

	// Calculate total violations (sum of all counts)
	new total_violations = 0
	for (new i = 0; i < g_discordViolationCount[id]; i++) {
		total_violations += g_discordCvarCounts[id][i]
	}

	pos += formatex(description[pos], charsmax(description) - pos,
		"**Player:** %s^n**SteamID:** %s^n**IP:** %s^n^n**Violations (%d total, %d unique):**^n",
		name, g_discordPlayerAuthid[id], g_discordPlayerIp[id], total_violations, g_discordViolationCount[id])

	// Add cvar list (integer format for the player's value on large cvars like rate/cmdrate;
	// the corrected side is the table string and needs no formatting)
	new i = 0
	for (; i < g_discordViolationCount[id] && pos < charsmax(description) - EMBED_ROW_ROOM; i++) {
		new shown[RAW_ANSWER_LEN + 2], times[12]
		if (g_discordCvarRaw[id][i][0] != EOS)
			formatex(shown, charsmax(shown), "`%s`", g_discordCvarRaw[id][i])
		else if (floatstr(g_discordCvarCorrected[id][i]) >= 100.0)
			formatex(shown, charsmax(shown), "%d", floatround(g_discordCvarValues[id][i], floatround_floor))
		else
			formatex(shown, charsmax(shown), "%.3f", g_discordCvarValues[id][i])
		if (g_discordCvarCounts[id][i] > 1)
			formatex(times, charsmax(times), " (x%d)", g_discordCvarCounts[id][i])

		pos += formatex(description[pos], charsmax(description) - pos, "• **%s**%s: %s → %s^n",
			g_discordCvarNames[id][i], times, shown, g_discordCvarCorrected[id][i])
	}
	if (i < g_discordViolationCount[id])
		formatex(description[pos], charsmax(description) - pos, "and %d more", g_discordViolationCount[id] - i)

	// Send to audit channel
	ktp_discord_send_embed_audit("<:KTP:1002382703020212245> CVAR Violations", description, KTP_DISCORD_COLOR_ORANGE)

	// Reset this player's buffer
	g_discordViolationCount[id] = 0
	g_discordPlayerAuthid[id][0] = 0
}

// ============================================================================
// DISCORD INTEGRATION
// ============================================================================
// Discord webhook logging now handled by ktp_discord.inc
// Config loaded from discord.ini via ktp_discord_load_config()
// Messages sent via ktp_discord_send_embed_audit()
