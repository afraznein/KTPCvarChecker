#!/bin/bash
# KTPCvarChecker Plugin Compiler - WSL/Linux version

set -e  # Exit on error

# A failed build must be VISIBLE, not merely non-zero. Callers pipe this script
# (`| tail`, `| tee`), and the shell then reports the PIPE's status -- so a failed
# build reads as exit 0 unless the log itself says so. Gate on the banners below,
# never on the exit code.
_ktp_build_exit() {
    local rc=$?
    # Private per-run dir: with a fixed path, two builds at once wipe each other's tree.
    if [ -n "${TEMP_BUILD:-}" ]; then rm -rf "$TEMP_BUILD"; fi
    if [ "$rc" -ne 0 ]; then
        echo ""
        echo "========================================"
        echo "[KTP-BUILD] FAILED: KTPCvarChecker compile.sh exited $rc"
        echo "========================================"
        echo "Nothing has been staged."
    fi
    exit "$rc"
}
trap _ktp_build_exit EXIT


echo "========================================"
echo "KTPCvarChecker Plugin Compiler (WSL)"
echo "========================================"
echo

# ============================================
# Path Configuration
# ============================================

# Resolve KTPAMXX. Order: explicit override -> sibling checkout -> the path this
# script used to hardcode. A contributor who clones the repos side by side gets
# the sibling case for free; nobody has to edit this file to build, which they
# previously did.
if [ -n "${KTPAMXX_ROOT:-}" ]; then
    KTPAMXX_DIR="$KTPAMXX_ROOT"
elif [ -d "$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)/../KTPAMXX" ]; then
    KTPAMXX_DIR="$(cd "$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)/../KTPAMXX" && pwd)"
else
    KTPAMXX_DIR="/mnt/n/Nein_/KTP Git Projects/KTPAMXX"
fi
KTPAMXX_BUILD="$KTPAMXX_DIR/obj-linux/packages/base/addons/ktpamx/scripting"
KTPAMXX_INCLUDES="$KTPAMXX_DIR/plugins/include"

# Handle both direct execution and piped execution
if [ -n "${BASH_SOURCE[0]}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else
    SCRIPT_DIR="/mnt/n/Nein_/KTP Git Projects/KTPCvarChecker"
fi
PLUGIN_NAME="ktp_cvar"
OUTPUT_DIR="$SCRIPT_DIR/compiled"
# Staging is the maintainer's local test tree; overridable, and every
# call site already skips it when absent, so a contributor just builds.
STAGE_DIR="${KTP_STAGING_DIR:-/mnt/n/Nein_/KTP Git Projects/KTP DoD Server/serverfiles/dod/addons/ktpamx/plugins}"
# Set KTP_NO_STAGE=1 to build WITHOUT touching the staging tree. Verifying a
# change to this script must not overwrite a staged artifact whose md5 is
# pinned to a reviewed build -- doing exactly that churned a wave pin on
# 2026-08-10. Every stage call site already tests -d, so a sentinel disables it.
[ -n "${KTP_NO_STAGE:-}" ] && STAGE_DIR="(staging disabled by KTP_NO_STAGE)"

# ============================================
# Validation
# ============================================

if [ ! -f "$KTPAMXX_BUILD/amxxpc" ]; then
    echo "[ERROR] KTPAMXX Linux compiler not found!"
    echo "        Expected: $KTPAMXX_BUILD/amxxpc"
    echo "        Please build KTPAMXX first: cd KTPAMXX && ./build_linux.sh"
    exit 1
fi

if [ ! -f "$KTPAMXX_INCLUDES/amxmodx.inc" ]; then
    echo "[ERROR] KTPAMXX includes not found!"
    echo "        Expected: $KTPAMXX_INCLUDES"
    exit 1
fi

if [ ! -f "$SCRIPT_DIR/$PLUGIN_NAME.sma" ]; then
    echo "[ERROR] Source file not found: $PLUGIN_NAME.sma"
    exit 1
fi

mkdir -p "$OUTPUT_DIR"

# ============================================
# Compile
# ============================================

echo "[INFO] Compiling $PLUGIN_NAME.sma..."
echo "       Compiler: $KTPAMXX_BUILD/amxxpc"
echo "       Includes: $KTPAMXX_INCLUDES"
echo

TEMP_BUILD="$(mktemp -d "${TMPDIR:-/tmp}/ktpbuild-ktp_cvar.XXXXXX")"

# Copy compiler and libraries
cp "$KTPAMXX_BUILD/amxxpc" "$TEMP_BUILD/"
cp "$KTPAMXX_BUILD/amxxpc32.so" "$TEMP_BUILD/"
cp -r "$KTPAMXX_INCLUDES" "$TEMP_BUILD/include"

# ktp_matchhandler.inc declares KTPMatchHandler's forwards, so a handler here whose
# signature drifts fails the compile instead of reading the wrong arguments. Prefer
# the MatchHandler checkout's copy; the vendored include/ copy is what CI builds with.
# A difference is fatal: a sibling checkout on a stale branch would otherwise build
# the fleet artifact against old signatures while CI stays green on the vendored one.
# KTP_ALLOW_MH_INC_DRIFT=1 builds anyway, with the sibling's copy.
MH_INC=""
if [ -n "${KTPMATCHHANDLER_ROOT:-}" ]; then
    MH_INC="$KTPMATCHHANDLER_ROOT/ktp_matchhandler.inc"
elif [ -f "$SCRIPT_DIR/../KTPMatchHandler/ktp_matchhandler.inc" ]; then
    MH_INC="$SCRIPT_DIR/../KTPMatchHandler/ktp_matchhandler.inc"
fi
VENDORED_MH_INC="$SCRIPT_DIR/include/ktp_matchhandler.inc"
if [ -n "$MH_INC" ] && [ -f "$MH_INC" ]; then
    sed 's/\r$//' "$MH_INC" > "$TEMP_BUILD/include/ktp_matchhandler.inc"
    echo "[INFO] ktp_matchhandler.inc: $MH_INC"
    if ! sed 's/\r$//' "$VENDORED_MH_INC" | cmp -s - "$TEMP_BUILD/include/ktp_matchhandler.inc"; then
        if [ "${KTP_ALLOW_MH_INC_DRIFT:-0}" = "1" ]; then
            echo "[WARN] include/ktp_matchhandler.inc differs from $MH_INC; building with the latter (KTP_ALLOW_MH_INC_DRIFT=1)."
        else
            echo "[ERROR] include/ktp_matchhandler.inc differs from $MH_INC."
            echo "        Put the KTPMatchHandler checkout on the commit you mean to build against and"
            echo "        refresh the vendored copy from it, or set KTP_ALLOW_MH_INC_DRIFT=1."
            exit 1
        fi
    fi
elif [ -n "${KTPMATCHHANDLER_ROOT:-}" ]; then
    echo "[ERROR] KTPMATCHHANDLER_ROOT is set but has no ktp_matchhandler.inc: $MH_INC"
    exit 1
else
    sed 's/\r$//' "$VENDORED_MH_INC" > "$TEMP_BUILD/include/ktp_matchhandler.inc"
    echo "[INFO] ktp_matchhandler.inc: vendored copy (no KTPMatchHandler checkout found)"
fi

# Generate build_info.inc for ktp_version_reporter — git SHA + build time
# get baked into the .amxx so `amx_ktp_versions` rcon can report what's
# actually deployed. Falls back to "unknown" off-toolchain.
# Resolve the SHA, and make a failure to resolve it VISIBLE. This value is baked
# into the .amxx and reported by `amx_ktp_versions` over rcon, so an artifact that
# bakes "unknown" cannot say where it came from -- and nothing in the build output
# used to say so.
#
# The way it fails is not obvious: building from a git WORKTREE under WSL cannot
# resolve the repo at all, because a worktree's .git is a FILE holding a WINDOWS
# path that WSL concatenates onto the cwd. `git rev-parse` then fails, the old
# `|| echo "unknown"` swallowed it, and GIT_DIRTY below is only computed when the
# SHA resolves -- so the result was indistinguishable from a legitimate clean
# off-toolchain build.
#
# KTP_BUILD_SHA_OVERRIDE lets a caller that knows the commit supply it.
# KTP_BUILD_REQUIRE_SHA=1 makes an unresolved SHA fatal, for release builds that
# must not ship without provenance. Neither is set by default, so an ordinary
# off-toolchain build still works and just says what it is doing.
if [ -n "${KTP_BUILD_SHA_OVERRIDE:-}" ]; then
    GIT_SHA="$KTP_BUILD_SHA_OVERRIDE"
elif GIT_SHA=$(git -C "$SCRIPT_DIR" rev-parse --short HEAD 2>/dev/null); then
    :
else
    GIT_SHA="unknown"
    echo "========================================"
    echo "[WARN] Could not resolve a git SHA for this build."
    echo "       The artifact will bake KTP_BUILD_SHA \"unknown\" and cannot report"
    echo "       its provenance via amx_ktp_versions."
    echo "       If this is a git worktree under WSL, that is the cause -- build from"
    echo "       a plain clone, or pass KTP_BUILD_SHA_OVERRIDE=<sha>."
    echo "       Set KTP_BUILD_REQUIRE_SHA=1 to make this fatal instead."
    echo "========================================"
    if [ "${KTP_BUILD_REQUIRE_SHA:-0}" = "1" ]; then
        echo "[KTP-BUILD] FAILED: KTP_BUILD_REQUIRE_SHA=1 and no SHA could be resolved."
        exit 1
    fi
fi
GIT_DIRTY=""
if [ "$GIT_SHA" != "unknown" ]; then
    # `git status --porcelain` rather than `git diff`: diff ignores the index, so a
    # staged-but-uncommitted change read as clean. And a FAILING git must not read
    # as dirty -- the old form was `! git diff --quiet`, which treats exit 128 (not
    # a repo, e.g. a worktree under WSL) identically to exit 1 (really dirty). With
    # KTP_BUILD_SHA_OVERRIDE set that produced a "-dirty" artifact from a clean tree.
    if _ktp_status=$(git -C "$SCRIPT_DIR" status --porcelain 2>/dev/null); then
        [ -n "$_ktp_status" ] && GIT_DIRTY="-dirty"
    else
        # Could not tell. Say so rather than claiming clean.
        GIT_DIRTY="-unverified"
    fi
fi
# KTP_BUILD_TIME_OVERRIDE makes a build replayable. This stamp is per-minute and
# gets baked into the .amxx, so without it the same commit cannot be rebuilt to the
# same md5 -- and the fleet keeps no rollback copy of the artifact a stage replaces.
BUILD_TIME="${KTP_BUILD_TIME_OVERRIDE:-$(date -u +%Y-%m-%dT%H:%MZ)}"
cat > "$TEMP_BUILD/include/build_info.inc" <<EOF
#define KTP_BUILD_SHA "${GIT_SHA}${GIT_DIRTY}"
#define KTP_BUILD_TIME "$BUILD_TIME"
EOF
echo "[INFO] build_info: SHA=${GIT_SHA}${GIT_DIRTY} BUILD_TIME=$BUILD_TIME"

# Convert line endings and copy source
sed 's/\r$//' "$SCRIPT_DIR/$PLUGIN_NAME.sma" > "$TEMP_BUILD/$PLUGIN_NAME.sma"

# Compile
cd "$TEMP_BUILD"
# `set -e` would kill the script here, so the check below never ran.
set +e
./amxxpc "$PLUGIN_NAME.sma" -i./include -o"$PLUGIN_NAME.amxx"
AMXXPC_RC=$?
set -e

if [ "$AMXXPC_RC" -ne 0 ]; then
    echo
    echo "========================================"
    echo "[FAILED] Compilation failed!"
    echo "========================================"
    exit 1
fi

# Copy output
cp "$PLUGIN_NAME.amxx" "$OUTPUT_DIR/"

echo
echo "========================================"
echo "[SUCCESS] Compilation successful!"
echo "========================================"
echo "Output: $OUTPUT_DIR/$PLUGIN_NAME.amxx"
echo

# ============================================
# Stage to Server
# ============================================

echo "[INFO] Staging to server..."
if [ ! -d "$STAGE_DIR" ]; then
    echo "[WARN] Stage directory does not exist: $STAGE_DIR"
    echo "       Skipping staging."
else
    cp "$OUTPUT_DIR/$PLUGIN_NAME.amxx" "$STAGE_DIR/$PLUGIN_NAME.amxx"
    echo "[OK] Staged: $STAGE_DIR/$PLUGIN_NAME.amxx"
fi

echo
echo "Done!"

# Success sentinel, last line on the only path that reaches here. A caller checks
# for this rather than for `$?`, which a pipe launders.
echo "[KTP-BUILD] OK: KTPCvarChecker compile.sh"
