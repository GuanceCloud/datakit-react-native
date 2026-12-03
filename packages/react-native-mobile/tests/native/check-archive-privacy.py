#!/usr/bin/env python3
"""Verify Guance privacy manifests and SDK ownership in an iOS archive."""
import argparse
from pathlib import Path
import plistlib
import subprocess


CRASH_DATA = {
    "NSPrivacyCollectedDataType": "NSPrivacyCollectedDataTypeCrashData",
    "NSPrivacyCollectedDataTypeLinked": True,
    "NSPrivacyCollectedDataTypeTracking": False,
    "NSPrivacyCollectedDataTypePurposes": ["NSPrivacyCollectedDataTypePurposeAnalytics"],
}


CORE_BRIDGE = "FTMobileReactNativeSDK"
REPLAY_BRIDGE = "FTSessionReplayReactNative"


def check_symbols(archive, app, core_owner, replay_owner):
    expected = {"FTTrackDataManager": core_owner, "FTSessionReplayFeature": replay_owner}
    owners = {name: [] for name in expected}
    for bundle in [app, *app.glob("Frameworks/*.framework")]:
        executable = plistlib.loads((bundle / "Info.plist").read_bytes())["CFBundleExecutable"]
        dwarf = archive / "dSYMs" / f"{bundle.name}.dSYM" / "Contents/Resources/DWARF" / executable
        binary = dwarf if dwarf.is_file() else bundle / executable
        symbols = subprocess.check_output(["xcrun", "nm", "-arch", "arm64", "-U", str(binary)], text=True)
        defined = {line.split()[-1] for line in symbols.splitlines() if line.strip()}
        for name, images in owners.items():
            if f"_OBJC_CLASS_$_{name}" in defined:
                images.append(bundle.name)
    for name, owner in expected.items():
        if owners[name] != ([owner] if owner else []):
            raise SystemExit(f"Unexpected owners for {name}: {owners[name]}, expected {owner}")
        print(f"PASS: {name}: {owner or 'absent'}")


def check_link_maps(directory, core_owner, replay_owner):
    maps = list(directory.rglob("*-LinkMap-normal-arm64.txt"))
    if not maps:
        raise SystemExit(f"No arm64 link maps found in {directory}")
    for product, owner in (("GuanceSDK", core_owner), ("GuanceSessionReplay", replay_owner)):
        inputs = [path.name.split("-LinkMap-", 1)[0] for path in maps
                  if f"/{product}.framework/{product}(" in path.read_text(errors="replace")]
        if inputs != ([owner] if owner else []):
            raise SystemExit(f"Unexpected link targets for {product} archive: {inputs}, expected {owner}")
        print(f"PASS: {product} archive inputs: {owner or 'absent'}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--linkage", required=True, choices=("static", "dynamic"))
    parser.add_argument("--replay", action="store_true")
    parser.add_argument("--provider", default="xcframework", choices=("xcframework", "cocoapods"))
    parser.add_argument("--link-maps", type=Path, help="One archive's IntermediateBuildFilesPath")
    args = parser.parse_args()
    app, = (args.archive / "Products/Applications").glob("*.app")
    core_owner = replay_owner = app
    frameworks = app / "Frameworks"
    if args.provider == "cocoapods":
        if args.linkage == "dynamic":
            core_owner = replay_owner = frameworks / "GuanceSDK.framework"
        manifests = [core_owner / "FTSDKPrivacyInfo.bundle/PrivacyInfo.xcprivacy"]
    else:
        if args.linkage == "dynamic":
            core_owner = frameworks / f"{CORE_BRIDGE}.framework"
            replay_owner = frameworks / f"{REPLAY_BRIDGE}.framework"
        manifests = [core_owner / "GuanceSDKPrivacy.bundle/PrivacyInfo.xcprivacy"]
        replay_manifest = replay_owner / "GuanceSessionReplayPrivacy.bundle/PrivacyInfo.xcprivacy"
        if args.replay:
            manifests.append(replay_manifest)
        elif replay_manifest.exists():
            raise SystemExit(f"Unexpected Replay privacy manifest: {replay_manifest.relative_to(app)}")
        for product in ("GuanceSDK", "GuanceSessionReplay"):
            if (frameworks / f"{product}.framework").exists():
                raise SystemExit(f"Unexpected standalone {product} framework in XCFramework mode")

    for path in manifests:
        if not path.is_file():
            raise SystemExit(f"Missing privacy manifest: {path.relative_to(app)}")
        with path.open("rb") as file:
            manifest = plistlib.load(file)
        if CRASH_DATA not in manifest.get("NSPrivacyCollectedDataTypes", []):
            raise SystemExit(f"Missing Crash Data declaration: {path.relative_to(app)}")
        print(f"PASS: {path.relative_to(app)} declares Crash Data")
    check_symbols(args.archive, app, core_owner.name, replay_owner.name if args.replay else None)
    if args.link_maps:
        core_archive_owner = core_owner.stem if args.provider == "xcframework" else None
        replay_archive_owner = replay_owner.stem if args.provider == "xcframework" and args.replay else None
        check_link_maps(args.link_maps, core_archive_owner, replay_archive_owner)


if __name__ == "__main__":
    main()
