#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/ios-common.sh"

CONFIGURATION="${IOS_CONFIGURATION:-Debug}"
SDK="${IOS_SDK:-iphonesimulator}"
DESTINATION="${IOS_TEST_DESTINATION:-}"
DERIVED_DATA_PATH="${IOS_DERIVED_DATA_PATH:-$IOS_ROOT_DIR/build/DerivedData}"

ios_generate_project

if [[ -z "$DESTINATION" ]]; then
    # A cold runner can report only placeholder destinations while runtimes register.
    for attempt in 1 2 3 4; do
        device_id="$(xcrun simctl list devices available --json | python3 -c '
import json, sys
phones = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(map(int, runtime.split(".iOS-")[-1].split("-")))
    for device in devices:
        if device["name"].startswith("iPhone "):
            phones.append((version, device["name"] == "iPhone 17", device["name"], device["udid"]))
if phones:
    print(max(phones)[-1])
')"
        if [[ -n "$device_id" ]]; then
            DESTINATION="platform=iOS Simulator,id=$device_id"
            break
        fi
        if [[ "$attempt" != 4 ]]; then sleep 5; fi
    done
    [[ -n "$DESTINATION" ]] || ios_die "No available iPhone simulator. Install an iOS runtime or set IOS_TEST_DESTINATION."
fi

# Keep local runs and the publication gate comprehensive by default.
set -- -test-timeouts-enabled YES -default-test-execution-time-allowance 180
case "${IOS_TEST_SCOPE:-full}" in
    full) ;;
    smoke)
        suite=ColorInvoUITests/ColorInvoControlInteractionUITests
        set -- "$@" -only-testing:ColorInvoUITests/PaletteTests \
            -only-testing:ColorInvoUITests/WallpaperImageAnalyzerTests \
            -only-testing:ColorInvoUITests/CarrierStorageTests \
            "-only-testing:$suite/testEmbeddedSlashCannotBecomeAnotherCarrier" \
            "-only-testing:$suite/testEnglishCarrierAndWallpaperLabels" \
            "-only-testing:$suite/testSetupRequiresValidCarrierAndPreservesChoicesWhenGoingBack" \
            "-only-testing:$suite/testSavedPaletteAndWallpaperVisibilitySurviveRelaunch" \
            "-only-testing:$suite/testWidgetChangesRequireApplyAndCanBeReverted"
        ;;
    *) ios_die "Unknown IOS_TEST_SCOPE" ;;
esac

xcodebuild "$@" \
    -project "$IOS_PROJECT_PATH" \
    -scheme "$IOS_SCHEME_NAME" \
    -configuration "$CONFIGURATION" \
    -sdk "$SDK" \
    -destination "$DESTINATION" \
    -derivedDataPath "$DERIVED_DATA_PATH" \
    CODE_SIGNING_ALLOWED=NO \
    test
