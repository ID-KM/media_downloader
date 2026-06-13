import 'dart:async';

class DownloadCallbackMessage {
  final String id;
  final int status;
  final int progress;
  const DownloadCallbackMessage(this.id, this.status, this.progress);
}

class DownloadCallbackHandler {
  static final DownloadCallbackHandler _instance = DownloadCallbackHandler._();
  factory DownloadCallbackHandler() => _instance;
  DownloadCallbackHandler._();

  final StreamController<DownloadCallbackMessage> _controller =
      StreamController<DownloadCallbackMessage>.broadcast();
  Stream<DownloadCallbackMessage> get onCallback => _controller.stream;

  void handle(String id, int status, int progress) {
    _controller.add(DownloadCallbackMessage(id, status, progress));
  }

  void dispose() {
    _controller.close();
  }
}
