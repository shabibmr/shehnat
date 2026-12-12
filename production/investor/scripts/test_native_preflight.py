import base64
import hashlib
import json
import os
import plistlib
import unittest
from unittest.mock import patch
from argparse import Namespace
from pathlib import Path
from tempfile import TemporaryDirectory

import native_preflight as module
from build_investor import release_version, smoke_options, staging_workflow_options, write_manifest
from verify_ios_build_settings import check_build_settings

ROOT = module.ROOT
STAGING = {"apiOrigin": "https://investor-staging.example.com", "firebaseProjectId": "investor-staging"}
PRODUCTION = {"apiOrigin": "https://investor.example.com", "firebaseProjectId": "investor-production"}


def options(platform):
    return {
        **smoke_options(platform),
        "API_BASE_URL": STAGING["apiOrigin"],
        "FIREBASE_PROJECT_ID": STAGING["firebaseProjectId"],
        "FIREBASE_API_KEY": "AIza" + "a" * 35,
        "INVESTOR_ENVIRONMENT": "staging",
        "INVESTOR_APPROVED_API_ORIGIN": STAGING["apiOrigin"],
        "INVESTOR_APPROVED_FIREBASE_PROJECT": STAGING["firebaseProjectId"],
    }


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
        for url in ("http://investor-staging.example.com", "https://another.example.com",
                    "https://localhost", "https://127.0.0.1", "https://[::1]",
                    "https://user@investor-staging.example.com", "https://investor-staging.example.com/api",
                    "https://investor-staging.example.com:443", "https://investor-staging.example.com?x=1"):
            v = options("android")
            v["API_BASE_URL"] = url
            self.assertTrue(module.validate("android", v), url)
            if url != "https://another.example.com":
                v["INVESTOR_APPROVED_API_ORIGIN"] = url
                self.assertTrue(module.validate("android", v), url)

    def test_environment_registry_requires_isolation(self):
        v = {key: value for key, value in options("web").items() if key not in module.TARGET}
        targets = {"staging": STAGING, "production": PRODUCTION}
        self.assertEqual(module.configure_release("web", "staging", v, targets), options("web"))
        with self.assertRaisesRegex(ValueError, "differs from the approved"):
            module.configure_release("web", "production", v, targets)
        with self.assertRaisesRegex(ValueError, "distinct"):
            module.configure_release("web", "production", v, {"staging": STAGING, "production": STAGING})
        with self.assertRaisesRegex(ValueError, "both approved targets"):
            module.configure_release("web", "production", v, {"production": PRODUCTION})

    def test_testing_artifact_is_disconnected_and_non_distributable(self):
        v = smoke_options("web")
        self.assertEqual(module.configure_release("web", "testing", v, None)["API_BASE_URL"],
                         module.SMOKE_ORIGIN)
        with self.assertRaisesRegex(ValueError, "disconnected"):
            module.configure_release("web", "testing", {**v, "API_BASE_URL": STAGING["apiOrigin"]}, None)
        self.assertTrue(module.validate("web", {**options("web"), "INVESTOR_ENVIRONMENT": "development"}))

    def test_staging_workflow_rejects_missing_origin_and_oidc_mismatch(self):
        env = dict(
            INVESTOR_API_ORIGIN=STAGING["apiOrigin"],
            FIREBASE_PROJECT_ID=STAGING["firebaseProjectId"], FIREBASE_WEB_APP_ID="1:123:web:abc123",
            FIREBASE_API_KEY="AIza" + "a" * 35, FIREBASE_MESSAGING_SENDER_ID="123",
            OIDC_AUDIENCE=STAGING["firebaseProjectId"],
            OIDC_ISSUER="https://securetoken.google.com/investor-staging",
        )
        with patch.dict(os.environ, env, clear=True):
            values, targets = staging_workflow_options()
            self.assertEqual(module.configure_release("web", "staging", values, targets), options("web"))
        with patch.dict(os.environ, env | {"OIDC_AUDIENCE": "another-project"}, clear=True):
            with self.assertRaisesRegex(ValueError, "OIDC configuration mismatch"):
                staging_workflow_options()
        with patch.dict(os.environ, env | {"INVESTOR_API_ORIGIN": ""}, clear=True):
            with self.assertRaisesRegex(ValueError, "INVESTOR_API_ORIGIN"):
                staging_workflow_options()

    def test_build_number_constraints(self):
        self.assertEqual(release_version(12)[1], 12)
        with self.assertRaises(ValueError):
            release_version(0)

    def test_manifest_binds_files_and_source_revision(self):
        with TemporaryDirectory() as directory:
            root = Path(directory)
            web = root / "build/web"
            web.mkdir(parents=True)
            (web / "index.html").write_bytes(b"test artifact")
            with patch("build_investor.ROOT", root):
                write_manifest(
                    Namespace(environment="testing", platform="web"), "0.1.0", 5, "a" * 40,
                    {"frameworkVersion": "3.50.2", "dartSdkVersion": "3.14.2"}, [web],
                )
            manifest = next((root / "build/investor-manifests").glob("*.json"))
            value = json.loads(manifest.read_text())
            self.assertEqual(value["sourceCommit"], "a" * 40)
            self.assertEqual(value["buildNumber"], 5)
            self.assertTrue(value["syntheticSmoke"])
            self.assertEqual(value["files"], [{
                "path": "build/web/index.html",
                "sha256": hashlib.sha256(b"test artifact").hexdigest(),
            }])

    def test_ios_callback_and_bundle_mismatch(self):
        v = options("ios")
        self.assertTrue(module.validate("ios", v, {}))
        s = ios_settings()
        s["FIREBASE_IOS_REVERSED_CLIENT_ID"] = "wrong"
        self.assertTrue(module.validate("ios", v, s))
        v["FIREBASE_IOS_BUNDLE_ID"] = "wrong.bundle"
        self.assertTrue(module.validate("ios", v, ios_settings()))

    def test_ios_actual_build_settings(self):
        v = options("ios")
        env = dict(ios_settings(), PRODUCT_BUNDLE_IDENTIFIER=v["FIREBASE_IOS_BUNDLE_ID"])
        def encoded(values):
            return ",".join(base64.b64encode(f"{key}={value}".encode()).decode()
                            for key, value in values)
        env["DART_DEFINES"] = encoded(list(v.items()) + [("FLUTTER_VERSION", "synthetic")])
        self.assertEqual(check_build_settings(env), [])
        self.assertTrue(check_build_settings(dict(env, PRODUCT_BUNDLE_IDENTIFIER="wrong")))
        self.assertTrue(check_build_settings(dict(env, FIREBASE_IOS_ENCODED_APP_ID="")))
        self.assertTrue(check_build_settings(dict(env, DART_DEFINES="invalid!")))
        self.assertTrue(check_build_settings(dict(env, DART_DEFINES=encoded(
            list(v.items()) + [("FIREBASE_APP_ID", v["FIREBASE_APP_ID"])]))))
        self.assertTrue(check_build_settings(dict(env, DART_DEFINES="")))

    def test_signing_and_callback_scaffolding(self):
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertIn('signingConfig = signingConfigs.getByName("release")', gradle)
        self.assertNotIn('signingConfig = signingConfigs.getByName("debug")', gradle)
        self.assertIn("dependsOn(verifyReleaseSigning)", gradle)
        plist = plistlib.loads((ROOT / "ios/Runner/Info.plist").read_bytes())
        schemes = plist["CFBundleURLTypes"][0]["CFBundleURLSchemes"]
        self.assertIn("$(FIREBASE_IOS_ENCODED_APP_ID)", schemes)
        self.assertIn("$(FIREBASE_IOS_REVERSED_CLIENT_ID)", schemes)
        project = (ROOT / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
        self.assertIn('verify_ios_build_settings.py', project)
        self.assertIn('Release|Profile', project)
        for name in ("Debug", "Release"):
            self.assertIn('InvestorFirebase.local.xcconfig', (ROOT / f"ios/Flutter/{name}.xcconfig").read_text())


if __name__ == "__main__":
    unittest.main()
