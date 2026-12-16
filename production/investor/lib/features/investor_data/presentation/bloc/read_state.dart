sealed class ReadState<T> {
  const ReadState();
}

final class ReadLoading<T> extends ReadState<T> {
  const ReadLoading();
}

final class ReadReady<T> extends ReadState<T> {
  const ReadReady(this.value, {this.loadingMore = false, this.pageError});
  final T value;
  final bool loadingMore;
  final Object? pageError;
}

final class ReadFailed<T> extends ReadState<T> {
  const ReadFailed(this.error);
  final Object error;
}
