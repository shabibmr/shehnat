"""Preflight and build a local Investor artifact. No deployment or publishing."""
import argparse
import fcntl
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from native_preflight import (
    PLATFORMS, ROOT, SMOKE_KEY, SMOKE_ORIGIN, SMOKE_PROJECT, BUNDLE_ID,
    configure_release, parse_json, read_xcconfig,
)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def smoke_options(platform):
    options = {
        "API_BASE_URL": SMOKE_ORIGIN, "FIREBASE_API_KEY": SMOKE_KEY,
        "FIREBASE_PROJECT_ID": SMOKE_PROJECT, "FIREBASE_APP_ID": f"1:123:{platform}:abc123",
        "FIREBASE_MESSAGING_SENDER_ID": "123",
    }
    if platform == "ios":
        options.update(
            FIREBASE_IOS_CLIENT_ID="123-test.apps.googleusercontent.com",
            FIREBASE_IOS_BUNDLE_ID=BUNDLE_ID,
        )
    return options


def staging_workflow_options():
    names = (
        "INVESTOR_API_ORIGIN", "FIREBASE_API_KEY", "FIREBASE_PROJECT_ID",
        "FIREBASE_WEB_APP_ID", "FIREBASE_MESSAGING_SENDER_ID", "OIDC_ISSUER", "OIDC_AUDIENCE",
    )
    for name in names:
        if not os.environ.get(name):
            raise ValueError(f"Missing staging Investor setting: {name}")
    project = os.environ["FIREBASE_PROJECT_ID"]
    if (
        os.environ["OIDC_ISSUER"] != f"https://securetoken.google.com/{project}"
        or os.environ["OIDC_AUDIENCE"] != project
    ):
        raise ValueError("Firebase project and backend OIDC configuration mismatch.")
    origin = os.environ["INVESTOR_API_ORIGIN"]
    options = {
        "API_BASE_URL": origin,
        "FIREBASE_API_KEY": os.environ["FIREBASE_API_KEY"],
        "FIREBASE_PROJECT_ID": project,
        "FIREBASE_APP_ID": os.environ["FIREBASE_WEB_APP_ID"],
        "FIREBASE_MESSAGING_SENDER_ID": os.environ["FIREBASE_MESSAGING_SENDER_ID"],
    }
    return options, {"staging": {"apiOrigin": origin, "firebaseProjectId": project}}


def preflight(args):
    ios = read_xcconfig(ROOT / "ios/Flutter/InvestorFirebase.local.xcconfig") if args.platform == "ios" else None
    if args.staging_workflow:
        options, targets = staging_workflow_options()
    elif args.environment == "testing":
        options, targets = smoke_options(args.platform), None
    else:
        if not args.options or not args.targets:
            raise ValueError("Provide both the public platform options and approved targets files.")
        options, targets = parse_json(args.options), parse_json(args.targets)
    defines = configure_release(args.platform, args.environment, options, targets, ios)
    if args.platform == "android" and not (ROOT / "android/key.properties").is_file():
        raise ValueError("Android release signing requires android/key.properties.")
    if args.environment == "production" and not args.build_number:
        raise ValueError("Production requires an explicit release build number.")
    if args.platform == "ios" and args.environment != "testing" and sys.platform != "darwin":
        raise ValueError("A signed iOS build requires an authorized macOS/Xcode build host.")
    return defines


def release_version(build_number):
    pubspec = (ROOT / "pubspec.yaml").read_text(encoding="utf-8")
    version = re.search(r"^version: ([0-9]+\.[0-9]+\.[0-9]+)\+([1-9][0-9]*)$", pubspec, re.M)
    if not version:
        raise ValueError("Expected a numeric MAJOR.MINOR.PATCH+BUILD version in pubspec.yaml.")
    number = build_number if build_number is not None else int(version[2])
    if not 0 < number <= 2_100_000_000:
        raise ValueError("Build number must be between 1 and 2100000000.")
    return version[1], number


def flutter_build(platform, smoke, path, version, number):
    flags = ["--release", f"--dart-define-from-file={path}", f"--build-name={version}",
             f"--build-number={number}"]
    if platform == "web":
        return ["web", "--base-href", "/investor/", *flags]
    if platform == "android":
        return ["apk" if smoke else "appbundle", *flags]
    if smoke:
        return ["ios", "--no-codesign", *flags]
    return ["ipa", *flags]


def artifact_paths(platform, smoke):
    if platform == "web":
        return [ROOT / "build/web"]
    if platform == "android":
        return [ROOT / ("build/app/outputs/flutter-apk/app-release.apk" if smoke
                        else "build/app/outputs/bundle/release/app-release.aab")]
    if smoke:
        return [ROOT / "build/ios/iphoneos/Runner.app"]
    return sorted((ROOT / "build/ios/ipa").glob("*.ipa"))


def file_identity(path):
    with path.open("rb") as artifact:
        return hashlib.file_digest(artifact, "sha256").hexdigest()


def write_manifest(args, version, number, sha, flutter, artifacts):
    files = []
    for artifact in artifacts:
        paths = sorted(path for path in artifact.rglob("*") if path.is_file()) if artifact.is_dir() else [artifact]
        files.extend({"path": str(path.relative_to(ROOT)), "sha256": file_identity(path)}
                     for path in paths)
    if not files:
        raise ValueError("Build output was empty.")
    manifest = {
        "schemaVersion": 1, "environment": args.environment, "platform": args.platform,
        "sourceCommit": sha, "version": version, "buildNumber": number,
        "flutterVersion": flutter["frameworkVersion"], "dartVersion": flutter["dartSdkVersion"],
        "syntheticSmoke": args.environment == "testing", "files": files,
    }
    label = f"investor-{args.environment}-{args.platform}-{version}+{number}-{sha[:12]}.json"
    path = ROOT / "build/investor-manifests" / label
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    temp.replace(path)
    print(f"Artifact manifest: {path.relative_to(ROOT)}")


def build(args, defines, version, number):
    sha = git("rev-parse", "HEAD")
    if args.environment != "testing":
        if git("status", "--porcelain", "--untracked-files=normal"):
            raise ValueError("Staging and production builds require a clean checkout.")
        if not re.fullmatch(r"[a-f0-9]{40}", sha):
            raise ValueError("Cannot identify the exact artifact source commit.")
    smoke = args.environment == "testing"
    before = {p: p.stat().st_mtime_ns for p in artifact_paths(args.platform, smoke) if p.is_file()}
    flutter = json.loads(subprocess.check_output(
        ["flutter", "--version", "--machine"], cwd=ROOT, text=True))
    with TemporaryDirectory(prefix="investor-build-") as directory:
        path = Path(directory) / "public-options.json"
        path.write_text(json.dumps(defines), encoding="utf-8")
        subprocess.run(["flutter", "pub", "get", "--enforce-lockfile"], cwd=ROOT, check=True)
        subprocess.run(["flutter", "build", *flutter_build(args.platform, smoke, path, version, number)],
                       cwd=ROOT, check=True)
    artifacts = artifact_paths(args.platform, smoke)
    if args.platform == "web":
        index = ROOT / "build/web/index.html"
        bootstrap = ROOT / "build/web/flutter_bootstrap.js"
        if '<base href="/investor/">' not in index.read_text(encoding="utf-8") or not bootstrap.stat().st_size:
            raise ValueError("Web build lacks the expected Investor base path or bootstrap.")
    if not artifacts or any(not p.exists() for p in artifacts):
        raise ValueError("Expected Investor build output was not generated.")
    if any(p.is_file() for p in artifacts):
        artifacts = [p for p in artifacts if p.stat().st_size and p.stat().st_mtime_ns != before.get(p)]
        if len(artifacts) != 1:
            raise ValueError("Expected exactly one newly built Investor artifact.")
    if git("rev-parse", "HEAD") != sha or (not smoke and git("diff", "--name-only", "HEAD")):
        raise ValueError("Source revision or tracked files changed during the build.")
    write_manifest(args, version, number, sha, flutter, artifacts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("environment", choices=("testing", "staging", "production"))
    parser.add_argument("platform", choices=PLATFORMS)
    parser.add_argument("--options", type=Path)
    parser.add_argument("--targets", type=Path)
    parser.add_argument("--build-number", type=int)
    parser.add_argument("--preflight-only", action="store_true")
    parser.add_argument("--staging-workflow", action="store_true",
                        help="Read protected staging workflow inputs from the environment.")
    args = parser.parse_args()
    if args.staging_workflow and (args.environment, args.platform) != ("staging", "web"):
        parser.error("--staging-workflow is available only for staging web")
    if (args.staging_workflow or args.environment == "testing") and (args.options or args.targets):
        parser.error("synthetic and staging workflow configurations do not accept override files")
    try:
        defines = preflight(args)
        version, number = release_version(args.build_number)
        print("Investor preflight passed.", flush=True)
        if not args.preflight_only:
            lock = ROOT / "build/.investor-build.lock"
            lock.parent.mkdir(parents=True, exist_ok=True)
            with lock.open("a") as handle:
                fcntl.flock(handle, fcntl.LOCK_EX)
                build(args, defines, version, number)
    except (OSError, json.JSONDecodeError):
        print("Could not read configuration or build output. Check the required files and build tools.", file=sys.stderr)
        return 1
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    except subprocess.CalledProcessError:
        print("Investor build command failed. See the tool output above.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
