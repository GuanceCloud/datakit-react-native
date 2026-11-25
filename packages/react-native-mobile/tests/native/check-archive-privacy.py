#!/usr/bin/env python3
"""Verify the Guance 1.6.9 SDK privacy manifests in an iOS Release archive."""
import argparse
from pathlib import Path
import plistlib


CRASH_DATA = {
    "NSPrivacyCollectedDataType": "NSPrivacyCollectedDataTypeCrashData",
    "NSPrivacyCollectedDataTypeLinked": True,
    "NSPrivacyCollectedDataTypeTracking": False,
    "NSPrivacyCollectedDataTypePurposes": ["NSPrivacyCollectedDataTypePurposeAnalytics"],
}


def manifest_path(app, product, linkage):
    if linkage == "dynamic":
        return app / "Frameworks" / f"{product}.framework" / "PrivacyInfo.xcprivacy"
    return app / f"{product}Privacy.bundle" / "PrivacyInfo.xcprivacy"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("--linkage", required=True, choices=("static", "dynamic"))
    parser.add_argument("--replay", action="store_true")
    args = parser.parse_args()
    app, = (args.archive / "Products/Applications").glob("*.app")
    core = manifest_path(app, "GuanceSDK", args.linkage)
    replay = manifest_path(app, "GuanceSessionReplay", args.linkage)
    for path in (core, replay) if args.replay else (core,):
        if not path.is_file():
            raise SystemExit(f"Missing privacy manifest: {path.relative_to(app)}")
        with path.open("rb") as file:
            manifest = plistlib.load(file)
        if CRASH_DATA not in manifest.get("NSPrivacyCollectedDataTypes", []):
            raise SystemExit(f"Missing Crash Data declaration: {path.relative_to(app)}")
        print(f"PASS: {path.relative_to(app)} declares Crash Data")
    if not args.replay and replay.exists():
        raise SystemExit(f"Unexpected Replay privacy manifest: {replay.relative_to(app)}")


if __name__ == "__main__":
    main()
