"""Verify signed Aite development products without reading any user records."""

import plistlib
import subprocess
import sys
from pathlib import Path


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def verify(app, mac):
    subprocess.run(["codesign", "--verify", "--strict", app], check=True)
    signed = subprocess.check_output(["codesign", "-d", "--entitlements", "-", "--xml", app])
    ent = plistlib.loads(signed)
    root = app / "Contents" if mac else app
    resources = root / "Resources" if mac else app
    info = plistlib.loads((root / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == "mx.andar.Aite", "Unexpected app ID")
    require(info["CFBundleSupportedPlatforms"] == (["MacOSX"] if mac else ["iPhoneOS"]), "Wrong platform")
    require(ent.get("com.apple.developer.icloud-container-identifiers") == ["iCloud.mx.andar.Aite"], "Wrong container")
    require("CloudKit" in ent.get("com.apple.developer.icloud-services", []), "Missing CloudKit")
    push = "com.apple.developer.aps-environment" if mac else "aps-environment"
    require(ent.get(push) == "development", "Expected development push")
    if mac:
        require(ent.get("com.apple.security.app-sandbox"), "Missing sandbox")
    else:
        require("remote-notification" in info.get("UIBackgroundModes", []), "Missing remote notifications")
    require((resources / "es.lproj/Localizable.strings").is_file(), "Missing Spanish catalog")
    manifests = list(resources.rglob("PrivacyInfo.xcprivacy"))
    require(resources / "PrivacyInfo.xcprivacy" in manifests and len(manifests) >= 2, "Missing privacy manifest")
    for path in manifests:
        policy = plistlib.loads(path.read_bytes())
        require(not policy.get("NSPrivacyTracking") and not policy.get("NSPrivacyCollectedDataTypes"),
                "Check privacy declarations")
    return ent["com.apple.developer.team-identifier"]


if __name__ == "__main__":
    require(len(sys.argv) == 3, "Usage: python3 verify-development-pair.py Mac.app iPhone.app")
    require(verify(Path(sys.argv[1]), True) == verify(Path(sys.argv[2]), False), "Different signing teams")
    print("Both signed Aite development products passed configuration checks.")
