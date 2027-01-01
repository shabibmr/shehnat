"""Validate Investor build configuration offline without printing its values."""
import argparse
import base64
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ENVIRONMENTS = ("development", "testing", "staging", "production")
PLATFORMS = ("web", "android", "ios")
FIREBASE = ("FIREBASE_API_KEY", "FIREBASE_PROJECT_ID", "FIREBASE_APP_ID",
            "FIREBASE_MESSAGING_SENDER_ID")
COMMON = ("API_BASE_URL", *FIREBASE)
IOS = ("FIREBASE_IOS_CLIENT_ID", "FIREBASE_IOS_BUNDLE_ID")
TARGET = ("INVESTOR_ENVIRONMENT", "INVESTOR_APPROVED_API_ORIGIN",
          "INVESTOR_APPROVED_FIREBASE_PROJECT")
# Public web push key. Optional: without it the web build has no push.
WEB_PUSH_KEY = "FIREBASE_VAPID_KEY"
BUNDLE_ID = "com.shehnat.shehnatInvestor"
SMOKE_ORIGIN = "https://investor-api.invalid"
SMOKE_PROJECT = "investor-testing"
SMOKE_KEY = "AIza" + "0" * 35
PROJECT_PATTERN = r"[a-z][a-z0-9-]{4,28}[a-z0-9]"
HOST_PATTERN = r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}"


def valid_https_origin(origin):
    if not re.fullmatch("https://" + HOST_PATTERN, origin):
        return False
    return origin.split(".")[-1] not in {
        "localhost", "local", "invalid", "test", "example", "internal",
    }


def parse_json(path):
    def unique_keys(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError("Duplicate configuration fields.")
            result[key] = value
        return result

    return json.loads(path.read_text(encoding="utf-8"), object_pairs_hook=unique_keys)


def read_xcconfig(path):
    settings = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("//"):
            continue
        key, sep, value = line.partition("=")
        if not sep or key.strip() in settings:
            raise ValueError("Invalid or duplicate local Xcode setting.")
        settings[key.strip()] = value.strip()
    return settings


def validate(platform, options, ios_settings=None):
    """Check the actual compile-time values shared by all release platforms."""
    required = (*COMMON, *TARGET, *(IOS if platform == "ios" else ()))
    if not isinstance(options, dict):
        return ["Build options must be a JSON object."]
    errors = []
    for name in required:
        value = options.get(name)
        if not isinstance(value, str) or not value or value != value.strip():
            errors.append(f"{name}: missing or invalid string")
    optional = (WEB_PUSH_KEY,) if platform == "web" else ()
    if set(options) - set(required) - set(optional):
        errors.append("Unexpected build options; use only the public configuration template.")
    if errors:
        return errors

    if options.get(WEB_PUSH_KEY) and not re.fullmatch(r"B[A-Za-z0-9_-]{86}", str(options[WEB_PUSH_KEY])):
        errors.append("FIREBASE_VAPID_KEY: invalid public web push key")
    environment, approved_origin, approved_project = (options[name] for name in TARGET)
    origin = options["API_BASE_URL"]
    project = options["FIREBASE_PROJECT_ID"]
    if environment == "testing":
        if (origin, project, options["FIREBASE_API_KEY"]) != (SMOKE_ORIGIN, SMOKE_PROJECT, SMOKE_KEY):
            errors.append("Testing release requires the disconnected synthetic configuration.")
    elif environment not in ("staging", "production"):
        errors.append("Distributable builds require the staging or production environment.")
    elif not valid_https_origin(origin) or project == SMOKE_PROJECT:
        errors.append("Distributable builds require a public HTTPS origin and a configured Firebase project.")
    if origin != approved_origin or project != approved_project:
        errors.append("API origin or Firebase project differs from the approved environment target.")
    if not re.fullmatch(PROJECT_PATTERN, project):
        errors.append("FIREBASE_PROJECT_ID: invalid project identifier")
    if not re.fullmatch(r"AIza[A-Za-z0-9_-]{35}", options["FIREBASE_API_KEY"]):
        errors.append("FIREBASE_API_KEY: invalid public API key format")
    sender = options["FIREBASE_MESSAGING_SENDER_ID"]
    app_id = options["FIREBASE_APP_ID"]
    if not re.fullmatch(r"[0-9]+", sender) or not re.fullmatch(
        rf"1:{re.escape(sender)}:{platform}:[a-fA-F0-9]+", app_id
    ):
        errors.append("FIREBASE_APP_ID: platform or messaging sender mismatch")
    if platform == "ios":
        if options["FIREBASE_IOS_BUNDLE_ID"] != BUNDLE_ID:
            errors.append("FIREBASE_IOS_BUNDLE_ID: does not match current Runner bundle ID")
        client = options["FIREBASE_IOS_CLIENT_ID"]
        if not re.fullmatch(r"[A-Za-z0-9-]+\.apps\.googleusercontent\.com", client):
            errors.append("FIREBASE_IOS_CLIENT_ID: invalid Google iOS client ID")
        settings = ios_settings or {}
        if settings.get("FIREBASE_IOS_ENCODED_APP_ID") != "app-" + app_id.replace(":", "-"):
            errors.append("iOS encoded app ID callback scheme does not match Firebase app ID")
        if settings.get("FIREBASE_IOS_REVERSED_CLIENT_ID") != ".".join(reversed(client.split("."))):
            errors.append("iOS reversed client ID callback scheme does not match Google client ID")
    return errors


def configure_release(platform, environment, options, targets, ios_settings=None):
    if not isinstance(options, dict) or set(options) & set(TARGET):
        raise ValueError("Use public options without inline target approvals.")
    if environment == "testing":
        target = {"apiOrigin": SMOKE_ORIGIN, "firebaseProjectId": SMOKE_PROJECT}
    else:
        if not isinstance(targets, dict) or set(targets) - {"staging", "production"}:
            raise ValueError("Provide an approved staging/production target registry.")
        for entry in targets.values():
            if (
                not isinstance(entry, dict) or set(entry) != {"apiOrigin", "firebaseProjectId"}
                or not isinstance(entry["apiOrigin"], str)
                or not valid_https_origin(entry["apiOrigin"])
                or not isinstance(entry["firebaseProjectId"], str)
                or not re.fullmatch(PROJECT_PATTERN, entry["firebaseProjectId"])
                or entry["firebaseProjectId"] == SMOKE_PROJECT
            ):
                raise ValueError("Invalid HTTPS origin or Firebase project in target registry.")
        if environment == "production" and set(targets) != {"staging", "production"}:
            raise ValueError("Production preflight requires both approved targets for isolation checks.")
        if len(targets) == 2 and any(
            targets["staging"][field] == targets["production"][field]
            for field in ("apiOrigin", "firebaseProjectId")
        ):
            raise ValueError("Staging and production must use distinct API origins and Firebase projects.")
        target = targets.get(environment)
        if target is None:
            raise ValueError("Requested environment has no approved target.")
    defines = {
        **options,
        "INVESTOR_ENVIRONMENT": environment,
        "INVESTOR_APPROVED_API_ORIGIN": target["apiOrigin"],
        "INVESTOR_APPROVED_FIREBASE_PROJECT": target["firebaseProjectId"],
    }
    errors = validate(platform, defines, ios_settings)
    if errors:
        raise ValueError("\n".join(errors))
    return defines


def decode_defines(encoded_defines):
    options = {}
    for encoded in filter(None, encoded_defines.split(",")):
        try:
            decoded = base64.b64decode(encoded, validate=True).decode("utf-8")
        except (ValueError, UnicodeError):
            raise ValueError("Invalid encoded Dart build definition.") from None
        key, sep, value = decoded.partition("=")
        if not sep or key in options:
            raise ValueError("Missing or duplicate Dart build definition.")
        options[key] = value
    return {key: options[key] for key in (*COMMON, *IOS, *TARGET) if key in options}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("platform", choices=PLATFORMS)
    parser.add_argument("options", nargs="?", type=Path)
    parser.add_argument("--environment", choices=("testing", "staging", "production"))
    parser.add_argument("--targets", type=Path)
    parser.add_argument("--encoded", action="store_true", help="Validate Gradle DART_DEFINES.")
    args = parser.parse_args()
    try:
        if args.encoded and args.platform == "android" and not args.options:
            errors = validate("android", decode_defines(os.environ.get("DART_DEFINES", "")))
            if errors:
                raise ValueError("\n".join(errors))
        elif args.options and args.environment and not args.encoded:
            ios = read_xcconfig(ROOT / "ios/Flutter/InvestorFirebase.local.xcconfig") if args.platform == "ios" else None
            targets = parse_json(args.targets) if args.targets else None
            configure_release(args.platform, args.environment, parse_json(args.options), targets, ios)
        else:
            parser.error("provide an options file and environment, or use android --encoded")
    except (OSError, json.JSONDecodeError):
        print("Unable to read platform configuration. Check required files and syntax.", file=sys.stderr)
        return 1
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    print("Investor build configuration passed offline validation.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
