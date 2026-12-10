import importlib.util
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("native_preflight", ROOT / "scripts/native_preflight.py")
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


def options(platform):
    result = dict(API_BASE_URL="https://staging.algoray.tech", FIREBASE_API_KEY="synthetic-only",
                  FIREBASE_PROJECT_ID="synthetic", FIREBASE_APP_ID=f"1:123:{platform}:abc123",
                  FIREBASE_MESSAGING_SENDER_ID="123")
    if platform == "ios":
        result.update(FIREBASE_IOS_CLIENT_ID="123-test.apps.googleusercontent.com",
                      FIREBASE_IOS_BUNDLE_ID="com.shehnat.shehnatInvestor")
    return result


def ios_settings():
    return dict(FIREBASE_IOS_ENCODED_APP_ID="app-1-123-ios-abc123",
                FIREBASE_IOS_REVERSED_CLIENT_ID="com.googleusercontent.apps.123-test")


class PreflightTests(unittest.TestCase):
    def test_valid_android_and_ios(self):
        self.assertEqual(module.validate("android", options("android")), [])
        self.assertEqual(module.validate("ios", options("ios"), ios_settings()), [])

    def test_missing_or_extra_values(self):
        v = options("android")
        v["FIREBASE_API_KEY"] = ""
        self.assertTrue(module.validate("android", v))
        v = options("android")
        v["keyPassword"] = "not-a-public-option"
        self.assertTrue(module.validate("android", v))

    def test_wrong_platform_or_sender(self):
        self.assertTrue(module.validate("android", options("ios")))
        v = options("android")
        v["FIREBASE_MESSAGING_SENDER_ID"] = "456"
        self.assertTrue(module.validate("android", v))

    def test_origin_restrictions(self):
        for url in ("http://staging.algoray.tech", "https://staging.algoray.tech.evil.test",
                    "https://user@staging.algoray.tech", "https://staging.algoray.tech/api",
                    "https://staging.algoray.tech:abc", "https://staging.algoray.tech?x=1"):
            v = options("android")
            v["API_BASE_URL"] = url
            self.assertTrue(module.validate("android", v), url)

    def test_ios_callback_and_bundle_mismatch(self):
        v = options("ios")
        self.assertTrue(module.validate("ios", v, {}))
        s = ios_settings()
        s["FIREBASE_IOS_REVERSED_CLIENT_ID"] = "wrong"
        self.assertTrue(module.validate("ios", v, s))
        v["FIREBASE_IOS_BUNDLE_ID"] = "wrong.bundle"
        self.assertTrue(module.validate("ios", v, ios_settings()))

    def test_signing_and_callback_scaffolding(self):
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertIn('signingConfig = signingConfigs.getByName("release")', gradle)
        self.assertNotIn('signingConfig = signingConfigs.getByName("debug")', gradle)
        self.assertIn("dependsOn(verifyReleaseSigning)", gradle)
        import plistlib
        plist = plistlib.loads((ROOT / "ios/Runner/Info.plist").read_bytes())
        schemes = plist["CFBundleURLTypes"][0]["CFBundleURLSchemes"]
        self.assertIn("$(FIREBASE_IOS_ENCODED_APP_ID)", schemes)
        self.assertIn("$(FIREBASE_IOS_REVERSED_CLIENT_ID)", schemes)
        for name in ("Debug", "Release"):
            self.assertIn('InvestorFirebase.local.xcconfig', (ROOT / f"ios/Flutter/{name}.xcconfig").read_text())


if __name__ == "__main__":
    unittest.main()
