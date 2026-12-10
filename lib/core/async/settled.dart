extension Settled on Future<Object?> {
  Future<void> get settled => then<void>((_) {}, onError: (Object _) {});
}
