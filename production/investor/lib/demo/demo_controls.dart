/// Present only while the real app can start the demo.
class DemoEntry {
  const DemoEntry(this.enter);
  final Future<void> Function() enter;
}

/// Present only inside the demo.
class DemoControls {
  const DemoControls({required this.exit, required this.reset});
  final Future<void> Function() exit, reset;
}
