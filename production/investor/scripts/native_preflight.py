"""Offline validation for public Firebase build options; does not build or deploy."""
import argparse
import json
import re
import sys
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
COMMON = ("API_BASE_URL", "FIREBASE_API_KEY", "FIREBASE_PROJECT_ID",
          "FIREBASE_APP_ID", "FIREBASE_MESSAGING_SENDER_ID")
IOS = ("FIREBASE_IOS_CLIENT_ID", "FIREBASE_IOS_BUNDLE_ID")


def validate(platform, options, ios_settings=None, *, staging_only=True):
    if not isinstance(options, dict):
        return ["Build options must be a JSON object."]
    errors = []
    required = COMMON + (IOS if platform == "ios" else ())
    for name in required:
        if not isinstance(options.get(name), str) or not options[name].strip() or options[name] != options[name].strip():
            errors.append(f"{name}: missing or invalid string")
    if set(options) - set(required):
        errors.append("Unexpected build options; use only the public configuration template.")
    if errors:
        return errors
    try:
        url = urlsplit(options["API_BASE_URL"])
        if (url.scheme != "https" or not url.hostname
                or (staging_only and url.hostname != "staging.algoray.tech")
                or url.username or url.password or url.port not in (None, 443)
                or url.path not in ("", "/") or url.query or url.fragment):
            errors.append("API_BASE_URL: expected an approved HTTPS origin" if not staging_only else "API_BASE_URL: expected the staging HTTPS origin")
    except ValueError:
        errors.append("API_BASE_URL: invalid HTTPS origin")
    sender = options["FIREBASE_MESSAGING_SENDER_ID"]
    app_id = options["FIREBASE_APP_ID"]
    if not re.fullmatch(r"[0-9]+", sender) or not re.fullmatch(r"1:" + re.escape(sender) + ":" + platform + r":[0-9a-fA-F]+", app_id):
        errors.append("FIREBASE_APP_ID: platform or messaging sender mismatch")
    if platform == "ios":
        if options["FIREBASE_IOS_BUNDLE_ID"] != "com.shehnat.shehnatInvestor":
            errors.append("FIREBASE_IOS_BUNDLE_ID: does not match current Runner bundle ID")
        client = options["FIREBASE_IOS_CLIENT_ID"]
        if not re.fullmatch(r"[A-Za-z0-9-]+\.apps\.googleusercontent\.com", client):
            errors.append("FIREBASE_IOS_CLIENT_ID: invalid Google iOS client ID")
        settings = ios_settings or {}
        if settings.get("FIREBASE_IOS_ENCODED_APP_ID") != "app-" + app_id.replace(":", "-").replace(".", "-"):
            errors.append("iOS encoded app ID callback scheme does not match Firebase app ID")
        if settings.get("FIREBASE_IOS_REVERSED_CLIENT_ID") != ".".join(reversed(client.split("."))):
            errors.append("iOS reversed client ID callback scheme does not match Google client ID")
    return errors


def read_xcconfig(path):
    settings = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("//"):
            continue
        key, sep, value = line.partition("=")
        if not sep or key.strip() in settings:
            raise ValueError("Invalid or duplicate local Xcode setting")
        settings[key.strip()] = value.strip()
    return settings


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=("android", "ios"))
    parser.add_argument("options", type=Path)
    args = parser.parse_args()
    try:
        options = json.loads(args.options.read_text(encoding="utf-8"))
        settings = read_xcconfig(ROOT / "ios/Flutter/InvestorFirebase.local.xcconfig") if args.platform == "ios" else None
        errors = validate(args.platform, options, settings)
    except (OSError, ValueError):
        print("Unable to read local platform configuration; check required files and syntax.", file=sys.stderr)
        return 1
    if args.platform == "android" and not (ROOT / "android/key.properties").is_file():
        errors.append("Android signing properties file is missing; Gradle verifies release key fields and keystore.")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print("Public configuration preflight passed. Actual Firebase registration, signer, native build and device UAT are not verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
