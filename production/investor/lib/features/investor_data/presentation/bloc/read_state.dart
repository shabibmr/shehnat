sealed class ReadState<T> {
  const ReadState();
}

final class ReadLoading<T> extends ReadState<T> {
  const ReadLoading();
}

final class ReadReady<T> extends ReadState<T> {
  const ReadReady(this.value);
  final T value;
}

final class ReadFailed<T> extends ReadState<T> {
  const ReadFailed(this.error);
  final Object error;
}
