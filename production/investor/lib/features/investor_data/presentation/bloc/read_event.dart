sealed class ReadEvent {
  const ReadEvent();
}

final class ReadRequested extends ReadEvent {
  const ReadRequested({this.silent = false});

  /// Keep showing the current value while reloading it.
  final bool silent;
}

final class ReadMoreRequested extends ReadEvent {
  const ReadMoreRequested();
}
