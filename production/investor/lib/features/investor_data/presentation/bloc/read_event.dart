sealed class ReadEvent {
  const ReadEvent();
}

final class ReadRequested extends ReadEvent {
  const ReadRequested();
}

final class ReadMoreRequested extends ReadEvent {
  const ReadMoreRequested();
}
