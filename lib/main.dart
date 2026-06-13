import 'dart:io';
import 'dart:isolate';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'app.dart';
import 'services/download_callback_handler.dart';

@pragma('vm:entry-point')
void downloadCallback(String id, int status, int progress) {
  final send = IsolateNameServer.lookupPortByName('downloader_send_port');
  send?.send([id, status, progress]);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isAndroid || Platform.isIOS) {
    await FlutterDownloader.initialize(debug: false, ignoreSsl: true);
    FlutterDownloader.registerCallback(downloadCallback);

    final receivePort = ReceivePort();
    IsolateNameServer.registerPortWithName(receivePort.sendPort, 'downloader_send_port');
    receivePort.listen((message) {
      if (message is List && message.length == 3) {
        DownloadCallbackHandler().handle(
          message[0] as String,
          message[1] as int,
          message[2] as int,
        );
      }
    });
  }

  runApp(const MediaDownloaderApp());
}
