extension Settled on Future<Object?> {
  /// Completes when this future does, whatever the outcome. For callers
  /// that only wait (a refresh indicator) while the outcome, error
  /// included, is already shown through the provider's state.
  Future<void> get settled => then<void>((_) {}, onError: (Object _) {});
}
