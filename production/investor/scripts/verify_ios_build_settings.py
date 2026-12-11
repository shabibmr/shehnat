"""Validate actual Xcode Release/Profile build settings without printing values."""
import base64
import binascii
import os
import sys

from native_preflight import COMMON, IOS, validate


def check_build_settings(env):
    options = {}
    required = set(COMMON + IOS)
    try:
        for encoded in env.get("DART_DEFINES", "").split(","):
            if not encoded:
                continue
            value = base64.b64decode(encoded, validate=True).decode("utf-8")
            key, sep, value = value.partition("=")
            if not sep:
                return ["Invalid Dart build definition."]
            if key in required:
                if key in options:
                    return ["Duplicate public Firebase build definition."]
                options[key] = value
    except (ValueError, UnicodeError, binascii.Error):
        return ["Invalid encoded Dart build definitions."]
    settings = {name: env.get(name, "") for name in (
        "FIREBASE_IOS_ENCODED_APP_ID", "FIREBASE_IOS_REVERSED_CLIENT_ID")}
    errors = validate("ios", options, settings, staging_only=False)
    if env.get("PRODUCT_BUNDLE_IDENTIFIER") != options.get("FIREBASE_IOS_BUNDLE_ID"):
        errors.append("Xcode bundle identifier does not match Firebase build options.")
    return errors


if __name__ == "__main__":
    errors = check_build_settings(os.environ)
    if errors:
        print("Investor iOS release configuration invalid:", file=sys.stderr)
        print("\n".join(errors), file=sys.stderr)
        sys.exit(1)
    print("Investor iOS build configuration consistency verified (not live provider validation).")
