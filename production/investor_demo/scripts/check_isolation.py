"""Fail CI if demo or shared UI gains an unapproved dependency or capability."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
ui = root.parent / "packages" / "shehnat_ui"

def runtime_dependencies(package):
    pubspec = (package / "pubspec.yaml").read_text()
    return pubspec.split("\ndependencies:\n", 1)[1].split("\ndev_dependencies:", 1)[0].strip()

if runtime_dependencies(root) != "flutter:\n    sdk: flutter\n  material_ui: ^1.13.0\n  shehnat_ui:\n    path: ../packages/shehnat_ui":
    raise SystemExit("Unexpected demo runtime dependency")
if runtime_dependencies(ui) != "material_ui: ^1.13.0\n  flutter:\n    sdk: flutter":
    raise SystemExit("Unexpected shared UI runtime dependency")

def check(package, allowed):
    for path in (package / "lib").rglob("*.dart"):
        source = path.read_text()
        for statement in re.findall(r"(?m)^\s*(?:import|export|part)\s+[^;]+;", source):
            references = re.findall(r"""['"]([^'"]+)['"]""", statement)
            if not references or any(reference not in allowed for reference in references):
                raise SystemExit(f"Disallowed import: {path}: {statement}")
        if re.search(r"(?i)(https?://|/api/v1|FirebaseAuth|FlutterSecureStorage|localStorage|MethodChannel|Image\.network|NetworkImage|dart:io|dart:html|dart:js)", source):
            raise SystemExit(f"External or persistent capability in {path}")

check(root, {"dart:async", "package:material_ui/material_ui.dart", "demo_session.dart", "package:shehnat_ui/shehnat_ui.dart"})
check(ui, {"package:material_ui/material_ui.dart", "tokens.dart", "src/tokens.dart", "src/theme.dart", "src/components.dart"})
print("Demo and shared UI runtime dependencies and imports isolated")
