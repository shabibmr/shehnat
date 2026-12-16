"""Validate actual Xcode Release/Profile build settings without printing values."""
import os
import sys

from native_preflight import decode_defines, validate


def check_build_settings(env):
    try:
        options = decode_defines(env.get("DART_DEFINES", ""))
    except ValueError as error:
        return [str(error)]
    settings = {name: env.get(name, "") for name in (
        "FIREBASE_IOS_ENCODED_APP_ID", "FIREBASE_IOS_REVERSED_CLIENT_ID")}
    errors = validate("ios", options, settings)
    if env.get("PRODUCT_BUNDLE_IDENTIFIER") != options.get("FIREBASE_IOS_BUNDLE_ID"):
        errors.append("Xcode bundle identifier does not match Firebase build options.")
    return errors


if __name__ == "__main__":
    errors = check_build_settings(os.environ)
    if errors:
        print("Investor iOS release configuration invalid:", file=sys.stderr)
        print("\n".join(errors), file=sys.stderr)
        sys.exit(1)
    print("Investor iOS build configuration passed offline validation.")
