"""Fail CI if the demo gains any unapproved runtime dependency or imports."""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
pubspec = (root / "pubspec.yaml").read_text()
runtime = pubspec.split("\ndependencies:\n", 1)[1].split("\ndev_dependencies:", 1)[0]
if runtime.strip() != "flutter:\n    sdk: flutter\n  material_ui: ^1.1.0":
    raise SystemExit("Unexpected demo runtime dependency")
allowed = {"dart:async", "package:material_ui/material_ui.dart", "demo_session.dart"}
for path in (root / "lib").rglob("*.dart"):
    source = path.read_text()
    for statement in re.findall(r"(?m)^\s*(?:import|export|part)\s+[^;]+;", source):
        references = re.findall(r"""['"]([^'"]+)['"]""", statement)
        if not references or any(reference not in allowed for reference in references):
            raise SystemExit(f"Disallowed demo import: {path.name}: {statement}")
    if re.search(r"(?i)(https?://|/api/v1|FirebaseAuth|FlutterSecureStorage|localStorage|MethodChannel)", source):
        raise SystemExit(f"External or persistent capability in {path.name}")
print("Demo runtime dependencies and imports isolated")
