#!/bin/bash
set -euo pipefail

REPO="WoojinAhn/GrokMeter"
BUNDLE_ID="com.woojin.CursorMeter"
CUSTOM_DEST="${APP_DEST+x}"
WORK_DIR=""
STAGE_DIR=""
PLACEMENT_STARTED=0
SUCCESS=0
INTERRUPTED=0
TARGETS=()
BACKUPS=()

fail() { echo "Error: $*" >&2; exit 1; }
occupied() { [ -e "$1" ] || [ -L "$1" ]; }
target_identity() {
    if occupied "$1"; then
        /usr/bin/stat -f '%d:%i' "$1"
    else
        printf 'absent\n'
    fi
}

move_to_empty() {
    local source="$1" destination="$2" identity="$3" status=0 nested
    [ "$identity" != absent ] && [ "$(target_identity "$source")" = "$identity" ] || return 1
    ! occupied "$destination" || return 1
    mv -n -h "$source" "$destination" || status=$?
    if [ "$(target_identity "$destination")" = "$identity" ] && ! occupied "$source"; then
        return "$status"
    fi
    # BSD mv can nest source inside a directory that appeared after the check.
    # Move only our verified object back; never remove the newly arrived target.
    nested="$destination/$(basename "$source")"
    if ! occupied "$source" && [ "$(target_identity "$nested")" = "$identity" ]; then
        mv -n -h "$nested" "$source" || true
    fi
    return 1
}

cleanup() {
    local status=$? i keep=0 identity
    trap - EXIT
    # A second signal must not interrupt recovery of displaced bundles.
    trap '' HUP INT TERM
    if [ -n "$STAGE_DIR" ]; then
        if [ "$SUCCESS" = 0 ]; then
            # mv into an occupied directory nests the backup. Clear only our
            # placed bundle first, and retain all recovery data if that fails.
            if [ "$PLACEMENT_STARTED" = 1 ] && ! occupied "$STAGE_DIR/new.app" && occupied "$APP_DEST"; then
                move_to_empty "$APP_DEST" "$STAGE_DIR/failed-new.app" "$STAGED_IDENTITY" || keep=1
            fi
            for ((i=${#BACKUPS[@]}-1; i>=0; i--)); do
                if occupied "${BACKUPS[$i]}"; then
                    identity=$(target_identity "${BACKUPS[$i]}") || identity=unknown
                    move_to_empty "${BACKUPS[$i]}" "${TARGETS[$i]}" "$identity" || keep=1
                fi
            done
        fi
        if [ "$keep" = 1 ]; then
            echo "Recovery required: original app backup retained at $STAGE_DIR" >&2
            status=1
        else
            rm -rf "$STAGE_DIR"
        fi
    fi
    [ -z "$WORK_DIR" ] || rm -rf "$WORK_DIR"
    exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

if ! MACHINE_ARCH=$(uname -m); then
    echo "Error: Could not determine this Mac's architecture."
    exit 1
fi

ASSET_SUFFIX=""
case "$MACHINE_ARCH" in
    arm64) ;;
    x86_64)
        # Rosetta terminals report x86_64 on Apple Silicon. -i treats the
        # absent translation key on Intel as normal, without hiding other errors.
        if ! TRANSLATED=$(sysctl -in sysctl.proc_translated); then
            echo "Error: Could not determine whether this terminal is running under Rosetta."
            exit 1
        fi
        case "$TRANSLATED" in
            1) ;;
            0|"") ASSET_SUFFIX="-x86_64" ;;
            *)
                echo "Error: Unexpected Rosetta status: ${TRANSLATED}."
                exit 1
                ;;
        esac
        ;;
    *)
        echo "Error: Unsupported architecture: ${MACHINE_ARCH}."
        exit 1
        ;;
esac

# File input keeps the complete response out of shell pipelines and leaves
# stdin available for the documented curl | bash installation command.
WORK_DIR=$(mktemp -d)
echo "Fetching latest release..."
if ! curl -fsL --connect-timeout 15 --max-time 60 "https://api.github.com/repos/${REPO}/releases/latest" -o "$WORK_DIR/release.json"; then
    fail "Could not reach the GitHub releases API. Download manually from https://github.com/${REPO}/releases/latest"
fi
cat > "$WORK_DIR/release.js" <<'JXA'
ObjC.import('Foundation');
function run(args) {
    var text = $.NSString.stringWithContentsOfFileEncodingError(args[0], $.NSUTF8StringEncoding, null);
    var release = JSON.parse(ObjC.unwrap(text));
    var version = release.tag_name;
    if (typeof version !== 'string' || !/^v?[0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z][0-9A-Za-z.-]*)?(?:\+[0-9A-Za-z][0-9A-Za-z.-]*)?$/.test(version))
        throw Error('Invalid release version');
    if (!Array.isArray(release.assets)) throw Error('Missing assets');
    var assets = Object.create(null);
    release.assets.forEach(function(asset) {
        if (!asset || typeof asset.name !== 'string' || typeof asset.browser_download_url !== 'string')
            throw Error('Malformed asset');
        if (Object.prototype.hasOwnProperty.call(assets, asset.name)) throw Error('Duplicate asset: ' + asset.name);
        assets[asset.name] = asset.browser_download_url;
    });
    var suffix = '-' + version.replace(/^v/, '') + args[1] + '.zip';
    var app = 'GrokMeter';
    if (!Object.prototype.hasOwnProperty.call(assets, app + suffix)) app = 'CursorMeter';
    var zip = app + suffix;
    if (!Object.prototype.hasOwnProperty.call(assets, zip)) throw Error('Missing native architecture asset: GrokMeter' + suffix);
    function url(name, optional) {
        if (!Object.prototype.hasOwnProperty.call(assets, name) && optional) return '-';
        var value = assets[name];
        if (!/^https:\/\/[^\/\s?#@]+\/[^\s]*$/.test(value)) throw Error('Invalid HTTPS asset URL: ' + name);
        return value;
    }
    return [version, app, zip, url(zip, false), url(zip + '.sha256', true)].join('\n');
}
JXA
if ! /usr/bin/osascript -l JavaScript "$WORK_DIR/release.js" "$WORK_DIR/release.json" "$ASSET_SUFFIX" </dev/null > "$WORK_DIR/selected"; then
    fail "Failed to parse release info."
fi
{
    IFS= read -r VERSION
    IFS= read -r APP_NAME
    IFS= read -r ZIP_NAME
    IFS= read -r ZIP_URL
    IFS= read -r CHECKSUM_URL
} < "$WORK_DIR/selected"

if [ "$CUSTOM_DEST" = x ]; then
    [ -n "$APP_DEST" ] || fail "APP_DEST must not be empty."
    if [ "$APP_NAME" = CursorMeter ] && [ "$(basename "$APP_DEST")" != CursorMeter.app ]; then
        fail "Legacy releases require an explicit CursorMeter.app destination."
    fi
else
    APP_INSTALL_DIR="${APP_INSTALL_DIR:-/Applications}"
    APP_DEST="$APP_INSTALL_DIR/$APP_NAME.app"
    if [ "$APP_NAME" = CursorMeter ] && occupied "$APP_INSTALL_DIR/GrokMeter.app"; then
        fail "Refusing a legacy release while GrokMeter.app is installed."
    fi
fi
# Resolve parent aliases (e.g. /var -> /private/var) for exact process matching.
PARENT=$(cd "$(dirname "$APP_DEST")" && pwd -P) || fail "Installation directory does not exist."
APP_DEST="$PARENT/$(basename "$APP_DEST")"
TARGETS=("$APP_DEST")
if [ "$CUSTOM_DEST" != x ] && [ "$APP_NAME" = GrokMeter ]; then
    TARGETS+=("$PARENT/CursorMeter.app")
fi

echo "Latest version: $VERSION"
ZIP_PATH="$WORK_DIR/$ZIP_NAME"
curl -fsL --connect-timeout 15 --max-time 300 "$ZIP_URL" -o "$ZIP_PATH"
if [ "$CHECKSUM_URL" != - ]; then
    curl -fsL --connect-timeout 15 --max-time 60 "$CHECKSUM_URL" -o "$ZIP_PATH.sha256"
    EXPECTED=$(awk '{print $1}' "$ZIP_PATH.sha256")
    ACTUAL=$(shasum -a 256 "$ZIP_PATH" | awk '{print $1}')
    [ -n "$EXPECTED" ] && [ "$EXPECTED" = "$ACTUAL" ] || fail "checksum mismatch for $ZIP_NAME. Existing installation was left untouched."
else
    echo "Note: release $VERSION publishes no checksum; skipping verification."
fi

validate_bundle() {
    local bundle="$1" expected="$2" executable part
    # Reject symlinked bundle/layout components before reading or signaling them.
    for part in "$bundle" "$bundle/Contents" "$bundle/Contents/Info.plist" "$bundle/Contents/MacOS"; do
        [ ! -L "$part" ] || return 1
    done
    [ -d "$bundle" ] && [ -f "$bundle/Contents/Info.plist" ] || return 1
    [ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$bundle/Contents/Info.plist" 2>/dev/null)" = "$BUNDLE_ID" ] || return 1
    executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$bundle/Contents/Info.plist" 2>/dev/null) || return 1
    case "$executable" in GrokMeter|CursorMeter) ;; *) return 1 ;; esac
    [ -z "$expected" ] || [ "$executable" = "$expected" ] || return 1
    [ ! -L "$bundle/Contents/MacOS/$executable" ] && [ -f "$bundle/Contents/MacOS/$executable" ] && [ -x "$bundle/Contents/MacOS/$executable" ] || return 1
    printf '%s\n' "$bundle/Contents/MacOS/$executable"
}

mkdir "$WORK_DIR/extract"
ditto -xk "$ZIP_PATH" "$WORK_DIR/extract"
NEW_APP="$WORK_DIR/extract/$APP_NAME.app"
validate_bundle "$NEW_APP" "$APP_NAME" >/dev/null || fail "Archive does not contain a valid $APP_NAME.app."
PROCESS_TARGETS=()
TARGET_IDENTITIES=()
EXPECTED_INSTALLED=""
[ "$APP_NAME" != CursorMeter ] || EXPECTED_INSTALLED=CursorMeter
for target in "${TARGETS[@]}"; do
    IDENTITY=$(target_identity "$target") || fail "Could not inspect installation target: $target"
    TARGET_IDENTITIES+=("$IDENTITY")
    if [ "$IDENTITY" != absent ]; then
        VALIDATED_EXECUTABLE=$(validate_bundle "$target" "$EXPECTED_INSTALLED") || fail "Refusing to replace an unrecognized app, newer GrokMeter bundle, or occupied path: $target"
        PROCESS_TARGETS+=("$VALIDATED_EXECUTABLE")
    fi
done
xattr -cr "$NEW_APP"
# Download cleanup must never own backups. Copy first; all subsequent app moves
# stay on the destination filesystem, including recovery after launch failure.
STAGE_DIR=$(mktemp -d "$PARENT/.grokmeter-install-XXXXXXXX")
ditto "$NEW_APP" "$STAGE_DIR/new.app"
STAGED_IDENTITY=$(target_identity "$STAGE_DIR/new.app") || fail "Could not inspect the staged app."

matches_target() {
    local executable="$1" index
    for ((index=0; index<${#PROCESS_TARGETS[@]}; index++)); do
        [ "$executable" != "${PROCESS_TARGETS[$index]}" ] || return 0
    done
    return 1
}
process_path() { ps -ww -p "$1" -o comm= 2>/dev/null || true; }
ps -ww -axo pid=,comm= > "$WORK_DIR/processes" || fail "Could not inspect running applications."
PIDS=()
while read -r pid executable; do
    if matches_target "$executable" && matches_target "$(process_path "$pid")"; then
        kill -TERM "$pid" 2>/dev/null || true
        PIDS+=("$pid")
    fi
done < "$WORK_DIR/processes"
for ((attempt=0; attempt<25; attempt++)); do
    alive=0
    for ((j=0; j<${#PIDS[@]}; j++)); do
        if matches_target "$(process_path "${PIDS[$j]}")"; then alive=1; fi
    done
    [ "$alive" = 1 ] || break
    sleep 0.2
done
[ "$alive" = 0 ] || fail "App did not quit within five seconds; installed bundles were left untouched."

# A launcher may restart an app with a different PID after the first scan.
# Abort instead of chasing replacements in an unbounded termination loop.
ps -ww -axo pid=,comm= > "$WORK_DIR/processes" || fail "Could not recheck running applications."
while read -r pid executable; do
    if matches_target "$executable" && matches_target "$(process_path "$pid")"; then
        fail "App restarted before replacement; installed bundles were left untouched."
    fi
done < "$WORK_DIR/processes"

# Defer signals across each move so its outcome is known before EXIT recovery.
trap 'INTERRUPTED=1' HUP INT TERM
for ((i=0; i<${#TARGETS[@]}; i++)); do
    IDENTITY=$(target_identity "${TARGETS[$i]}") || fail "Could not recheck installation target."
    [ "$IDENTITY" = "${TARGET_IDENTITIES[$i]}" ] || fail "Installation target changed; refusing to replace ${TARGETS[$i]}."
    BACKUPS+=("$STAGE_DIR/backup-$i.app")
    if [ "${TARGET_IDENTITIES[$i]}" != absent ]; then
        mv "${TARGETS[$i]}" "${BACKUPS[$i]}" || fail "Could not back up ${TARGETS[$i]}."
        IDENTITY=$(target_identity "${BACKUPS[$i]}") || fail "Could not inspect the displaced target."
        [ "$IDENTITY" = "${TARGET_IDENTITIES[$i]}" ] || fail "Installation target changed during backup; restoring the displaced object."
    fi
    [ "$INTERRUPTED" = 0 ] || fail "Installation interrupted."
done
PLACEMENT_STARTED=1
move_to_empty "$STAGE_DIR/new.app" "$APP_DEST" "$STAGED_IDENTITY" || fail "Could not place the new app without replacing an unexpected target."
[ "$INTERRUPTED" = 0 ] || fail "Installation interrupted."
echo "Launching $APP_NAME..."
open -n "$APP_DEST" || fail "Could not launch $APP_NAME; restoring the previous installation."
[ "$INTERRUPTED" = 0 ] || fail "Installation interrupted."
[ "$(target_identity "$APP_DEST")" = "$STAGED_IDENTITY" ] || fail "Installed app changed before completion; retaining recovery data."
SUCCESS=1
echo "Done! $APP_NAME $VERSION installed."
