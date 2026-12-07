/// Filled by [CloudUiNotifier] so local writes can push without a circular import.
Future<void> Function()? onLocalDataChanged;

void notifyLocalDataChanged() {
  final hook = onLocalDataChanged;
  if (hook != null) {
    // ignore: discarded_futures
    hook();
  }
}
