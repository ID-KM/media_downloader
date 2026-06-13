import 'dart:async';
import 'dart:io';
import 'package:flutter_downloader/flutter_downloader.dart' hide DownloadTask;
import 'package:path_provider/path_provider.dart';
import '../core/logger.dart';
import '../models/download_task.dart';
import '../models/media_info.dart';

class BackgroundDownloadService {
  static final BackgroundDownloadService _instance = BackgroundDownloadService._();
  factory BackgroundDownloadService() => _instance;
  BackgroundDownloadService._();

  final StreamController<DownloadTask> _progressController =
      StreamController<DownloadTask>.broadcast();
  Stream<DownloadTask> get onProgress => _progressController.stream;

  Future<String> _getSaveDir() async {
    if (Platform.isAndroid) {
      try {
        final dir = Directory('/storage/emulated/0/Download/MediaDownloader');
        if (!await dir.exists()) await dir.create(recursive: true);
        final test = File('${dir.path}/.test');
        await test.writeAsString('');
        await test.delete();
        return dir.path;
      } catch (_) {
        Logger.w('BackgroundDownloadService', 'Direct path blocked, using external storage dir');
      }
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        final dir = Directory('${ext.path}/MediaDownloader');
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir.path;
      }
    }
    final dir = await getApplicationDocumentsDirectory();
    final sub = Directory('${dir.path}/MediaDownloader');
    if (!await sub.exists()) await sub.create(recursive: true);
    return sub.path;
  }

  String _sanitizeFileName(String title, String ext) {
    final cleaned = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final trimmed = cleaned.trim();
    if (trimmed.isEmpty) return 'download_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final maxLen = 80;
    final truncated = trimmed.length > maxLen ? trimmed.substring(0, maxLen) : trimmed;
    return '$truncated.$ext';
  }

  Future<String?> enqueueDownload(MediaInfo media, StreamOption option, {bool convertToMp3 = false}) async {
    final saveDir = await _getSaveDir();
    final ext = option.container ?? 'mp4';
    final fileName = _sanitizeFileName(media.title, ext);

    final taskId = await FlutterDownloader.enqueue(
      url: option.url,
      savedDir: saveDir,
      fileName: fileName,
      showNotification: true,
      openFileFromNotification: true,
      headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
    );

    Logger.i('BackgroundDownloadService', 'Enqueued: $fileName (id: $taskId)');
    return taskId;
  }

  Future<List<DownloadTask>> loadTasks() async {
    final raw = await FlutterDownloader.loadTasks();
    if (raw == null) return [];
    return raw.map((t) {
      final status = switch (t.status) {
        DownloadTaskStatus.undefined => DownloadStatus.pending,
        DownloadTaskStatus.enqueued => DownloadStatus.pending,
        DownloadTaskStatus.running => DownloadStatus.downloading,
        DownloadTaskStatus.complete => DownloadStatus.completed,
        DownloadTaskStatus.failed => DownloadStatus.failed,
        DownloadTaskStatus.canceled => DownloadStatus.cancelled,
        DownloadTaskStatus.paused => DownloadStatus.pending,
      };
      return DownloadTask(
        id: t.taskId,
        url: t.url,
        title: t.filename ?? '',
        streamOption: const StreamOption(label: '', url: ''),
        savePath: '${t.savedDir}/${t.filename ?? ""}',
        status: status,
        progress: t.progress / 100.0,
      );
    }).toList();
  }

  Future<void> cancelTask(String taskId) async {
    await FlutterDownloader.cancel(taskId: taskId);
  }

  Future<void> pauseTask(String taskId) async {
    await FlutterDownloader.pause(taskId: taskId);
  }

  Future<String?> resumeTask(String taskId) async {
    return await FlutterDownloader.resume(taskId: taskId);
  }

  Future<void> retryTask(String taskId) async {
    await FlutterDownloader.retry(taskId: taskId);
  }

  void dispose() {
    _progressController.close();
  }
}
