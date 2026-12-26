#!/usr/bin/env bash

APP_STORE_AUTH_ARGS=()
IOS_PROVISIONING_ARGS=()

IOS_ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IOS_APP_DIR="${IOS_APP_DIR:-$IOS_ROOT_DIR/apps/ios}"

ios_load_env_file() {
    local env_path="$1"

    if [[ ! -f "$env_path" ]]; then
        return
    fi

    local line
    local key
    local value

    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" == \#* || "$line" != *=* ]] && continue

        key="${line%%=*}"
        value="${line#*=}"

        [[ "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
        [[ -z "${!key+x}" ]] || continue

        printf -v "$key" '%s' "$value"
        export "$key"
    done <"$env_path"
}

ios_load_team_id_file() {
    local env_path="$1"

    if [[ ! -f "$env_path" || -n "${APPLE_TEAM_ID:-}" ]]; then
        return
    fi

    local line
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" == APPLE_TEAM_ID=* ]] || continue
        APPLE_TEAM_ID="${line#*=}"
        export APPLE_TEAM_ID
        return
    done <"$env_path"
}

ios_load_env() {
    if [[ -n "${IOS_ENV_FILE:-}" ]]; then
        ios_load_env_file "$IOS_ENV_FILE"
    else
        ios_load_env_file "$IOS_ROOT_DIR/.env.local"
        ios_load_env_file "$IOS_ROOT_DIR/.env"
    fi

    ios_apply_env_aliases

    if [[ -z "${APPLE_TEAM_ID:-}" ]]; then
        ios_load_team_id_file "${IOS_ONTRACK_ENV_FILE:-$IOS_ROOT_DIR/../OnTrack/.env}"
    fi
}

ios_export_if_missing() {
    local target="$1"
    local source="$2"
    local source_value="${!source-}"
    local target_value="${!target-}"

    if [[ -n "$target_value" || -z "$source_value" ]]; then
        return 0
    fi

    printf -v "$target" '%s' "$source_value"
    export "$target"
}

ios_apply_env_aliases() {
    ios_export_if_missing ASC_KEY_ID ASC_API_KEY
    ios_export_if_missing ASC_KEY_ID ASC_API_KEY_ID
    ios_export_if_missing ASC_KEY_PATH ASC_API_KEY_PATH
    ios_export_if_missing ASC_ISSUER_ID ASC_API_ISSUER_ID
}

ios_load_env

IOS_PROJECT_PATH="${IOS_PROJECT:-$IOS_APP_DIR/ColorInvo.xcodeproj}"
IOS_PROJECT_SPEC_PATH="${IOS_PROJECT_SPEC:-$IOS_APP_DIR/project.yml}"
IOS_SCHEME_NAME="${IOS_SCHEME:-ColorInvo}"
IOS_BUNDLE_ID_VALUE="${IOS_BUNDLE_ID:-dev.hsichen.colorinvo}"
IOS_WIDGET_BUNDLE_ID_VALUE="${IOS_WIDGET_BUNDLE_ID:-dev.hsichen.colorinvo.widget}"
IOS_APP_GROUP_ID_VALUE="${IOS_APP_GROUP_ID:-group.dev.hsichen.colorinvo}"

ios_die() {
    echo "$*" >&2
    exit 1
}

ios_generate_project() {
    command -v xcodegen >/dev/null || ios_die "xcodegen is required. Install it before running iOS scripts."
    xcodegen generate --spec "$IOS_PROJECT_SPEC_PATH" --project "$IOS_APP_DIR" --project-root "$IOS_APP_DIR" "$@"
    "$IOS_ROOT_DIR/scripts/ios-patch-project-capabilities.sh"
}

ios_project_build_setting() {
    local setting_name="$1"
    local fallback="$2"
    local project_file="$IOS_PROJECT_PATH/project.pbxproj"

    if [[ ! -f "$project_file" ]]; then
        printf '%s\n' "$fallback"
        return
    fi

    local setting_value
    setting_value="$(
        awk -F= -v key="$setting_name" '
            $1 ~ key {
                gsub(/[;[:space:]]/, "", $2)
                print $2
                exit
            }
        ' "$project_file"
    )"

    printf '%s\n' "${setting_value:-$fallback}"
}

ios_next_build_number() {
    local build_number="$1"

    if [[ "$build_number" =~ ^[0-9]+$ ]]; then
        printf '%s\n' "$((build_number + 1))"
        return
    fi

    printf '%s\n' "$build_number"
}

ios_resolve_release_versions() {
    local project_marketing_version
    local project_build_number

    project_marketing_version="$(ios_project_build_setting MARKETING_VERSION "0.1.0")"
    project_build_number="$(ios_project_build_setting CURRENT_PROJECT_VERSION "1")"

    IOS_MARKETING_VERSION="${IOS_MARKETING_VERSION:-$project_marketing_version}"
    IOS_BUILD_NUMBER="${IOS_BUILD_NUMBER:-$project_build_number}"

    if [[ "${IOS_RELEASE_PROMPT:-0}" == "1" && -t 0 ]]; then
        local prompted_value
        local suggested_build_number
        suggested_build_number="$(ios_next_build_number "$project_build_number")"

        read -r -p "Marketing version [$IOS_MARKETING_VERSION]: " prompted_value
        IOS_MARKETING_VERSION="${prompted_value:-$IOS_MARKETING_VERSION}"

        read -r -p "Build number [$suggested_build_number]: " prompted_value
        IOS_BUILD_NUMBER="${prompted_value:-$suggested_build_number}"
    fi

    export IOS_MARKETING_VERSION
    export IOS_BUILD_NUMBER
}

ios_set_app_store_auth_args() {
    local incomplete_mode="${1:-error}"

    APP_STORE_AUTH_ARGS=()
    ios_detect_app_store_key_path

    if [[ -z "${ASC_KEY_PATH:-}${ASC_KEY_ID:-}${ASC_ISSUER_ID:-}" ]]; then
        return
    fi

    if [[ -z "${ASC_KEY_PATH:-}" || -z "${ASC_KEY_ID:-}" || -z "${ASC_ISSUER_ID:-}" ]]; then
        if [[ "$incomplete_mode" == "ignore" ]]; then
            return 0
        fi

        ios_die "App Store Connect auth is incomplete. Set ASC_KEY_ID (or ASC_API_KEY), ASC_ISSUER_ID, and ASC_KEY_PATH together."
    fi

    APP_STORE_AUTH_ARGS=(
        -authenticationKeyPath "$ASC_KEY_PATH"
        -authenticationKeyID "$ASC_KEY_ID"
        -authenticationKeyIssuerID "$ASC_ISSUER_ID"
    )
}

ios_detect_app_store_key_path() {
    [[ -z "${ASC_KEY_ID:-}" || -n "${ASC_KEY_PATH:-}" ]] && return

    local candidate
    for candidate in \
        "$HOME/.appstoreconnect/private_keys/AuthKey_${ASC_KEY_ID}.p8" \
        "$HOME/Downloads/AuthKey_${ASC_KEY_ID}.p8"
    do
        if [[ -f "$candidate" ]]; then
            ASC_KEY_PATH="$candidate"
            export ASC_KEY_PATH
            return
        fi
    done
}

ios_set_provisioning_args() {
    IOS_PROVISIONING_ARGS=()

    if [[ "${IOS_ALLOW_PROVISIONING_UPDATES:-1}" != "0" ]]; then
        IOS_PROVISIONING_ARGS=(-allowProvisioningUpdates)
    fi
}

ios_devicectl() {
    local stderr_path
    stderr_path="$(mktemp)"
    local status

    if xcrun devicectl "$@" 2>"$stderr_path"; then
        status=0
    else
        status=$?
    fi

    if [[ -s "$stderr_path" ]]; then
        awk '
            index($0, "Failed to load provisioning paramter list") == 0 && index($0, "`devicectl manage create` may support a reduced set of arguments.") == 0 {
                    print > "/dev/stderr"
                }
        ' "$stderr_path"
    fi

    rm -f "$stderr_path"
    return "$status"
}

ios_require_development_team() {
    local action="$1"

    [[ -n "${APPLE_TEAM_ID:-}" ]] && return

    ios_die "APPLE_TEAM_ID is required for $action. Copy .env.example to .env and set APPLE_TEAM_ID to your Apple Developer Team ID."
}

ios_detect_device_id() {
    local devices_json
    devices_json="$(mktemp)"
    local devicectl_args=(list devices --json-output "$devices_json")

    if [[ -n "${IOS_DEVICECTL_TIMEOUT_SECONDS:-}" ]]; then
        devicectl_args+=(--timeout "$IOS_DEVICECTL_TIMEOUT_SECONDS")
    fi

    if ! ios_devicectl "${devicectl_args[@]}" >/dev/null; then
        rm -f "$devices_json"
        return 1
    fi

    local device_count
    device_count="$(plutil -extract result.devices raw -o - "$devices_json" 2>/dev/null || true)"

    local device_id=""
    local fallback_device_id=""
    local index=0
    local pairing_state
    local tunnel_state
    local udid

    while [[ "$device_count" =~ ^[0-9]+$ && "$index" -lt "$device_count" ]]; do
        udid="$(plutil -extract "result.devices.$index.hardwareProperties.udid" raw -o - "$devices_json" 2>/dev/null || true)"

        if [[ -n "$udid" && -z "$fallback_device_id" ]]; then
            fallback_device_id="$udid"
        fi

        pairing_state="$(plutil -extract "result.devices.$index.connectionProperties.pairingState" raw -o - "$devices_json" 2>/dev/null || true)"
        tunnel_state="$(plutil -extract "result.devices.$index.connectionProperties.tunnelState" raw -o - "$devices_json" 2>/dev/null || true)"

        if [[ -n "$udid" && "$pairing_state" == "paired" && "$tunnel_state" != "unavailable" ]]; then
            device_id="$udid"
            break
        fi

        index="$((index + 1))"
    done

    device_id="${device_id:-$fallback_device_id}"
    rm -f "$devices_json"

    [[ -n "$device_id" ]] && printf '%s\n' "$device_id"
}

ios_write_export_options_plist() {
    python3 - "$1" "${IOS_EXPORT_METHOD_VALUE}" "${IOS_EXPORT_DESTINATION_VALUE}" \
        "${IOS_SIGNING_STYLE_VALUE}" "${IOS_EXPORT_TEAM_ID_VALUE:-${APPLE_TEAM_ID:-}}" \
        "${IOS_STRIP_SWIFT_SYMBOLS_VALUE}" "${IOS_UPLOAD_SYMBOLS_VALUE}" \
        "${IOS_APP_PROFILE:-}" "${IOS_WIDGET_PROFILE:-}" <<'PYPLIST'
import plistlib, sys
path, method, destination, style, team, strip, symbols, app, widget = sys.argv[1:]
data = dict(method=method, destination=destination, signingStyle=style,
            stripSwiftSymbols=strip == 'true', uploadSymbols=symbols == 'true')
if team: data['teamID'] = team
if style == 'manual':
    data['manageAppVersionAndBuildNumber'] = False
    if not app or not widget: raise SystemExit('Manual signing requires IOS_APP_PROFILE and IOS_WIDGET_PROFILE.')
    data['provisioningProfiles'] = {'dev.hsichen.colorinvo': app, 'dev.hsichen.colorinvo.widget': widget}
    data['signingCertificate'] = 'Apple Distribution'
with open(path, 'wb') as f: plistlib.dump(data, f)
PYPLIST
}
