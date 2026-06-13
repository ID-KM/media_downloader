import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_downloader/flutter_downloader.dart' hide DownloadTask;
import 'package:path_provider/path_provider.dart';
import '../core/logger.dart';
import '../models/download_task.dart';
import '../models/media_info.dart';
import 'download_callback_handler.dart';

class DownloadService {
  final Map<String, DownloadTask> _tasks = {};
  final List<String> _taskOrder = [];
  final Map<String, String> _flutterIdToLocalId = {};
  int _taskCounter = 0;
  DateTime? _lastNotifyTime;
  StreamSubscription<DownloadCallbackMessage>? _callbackSub;
  Timer? _pollTimer;

  final List<void Function(DownloadTask)> onProgress = [];
  final List<void Function(DownloadTask)> onComplete = [];
  final List<void Function(DownloadTask, String)> onError = [];

  DownloadService() {
    _callbackSub = DownloadCallbackHandler().onCallback.listen(_onCallback);
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _pollFlutterTasks());
  }

  List<DownloadTask> get tasks {
    return _taskOrder.map((id) => _tasks[id]).whereType<DownloadTask>().toList()
      ..addAll(_tasks.values.where((t) => !_taskOrder.contains(t.id)));
  }

  int _nextId() => ++_taskCounter;

  void _onCallback(DownloadCallbackMessage msg) {
    final localId = _flutterIdToLocalId[msg.id];
    if (localId == null) {
      return;
    }

    final task = _tasks[localId];
    if (task == null) return;

    final flutterStatus = DownloadTaskStatus.values[msg.status];
    final ourStatus = switch (flutterStatus) {
      DownloadTaskStatus.undefined => DownloadStatus.pending,
      DownloadTaskStatus.enqueued => DownloadStatus.pending,
      DownloadTaskStatus.running => DownloadStatus.downloading,
      DownloadTaskStatus.complete => DownloadStatus.completed,
      DownloadTaskStatus.failed => DownloadStatus.failed,
      DownloadTaskStatus.canceled => DownloadStatus.cancelled,
      DownloadTaskStatus.paused => DownloadStatus.pending,
    };
    final progress = msg.progress / 100.0;

    _tasks[localId] = task.copyWith(
      status: ourStatus,
      progress: progress,
      receivedBytes: task.totalBytes != null && task.totalBytes! > 0
          ? (progress * task.totalBytes!).round()
          : 0,
    );

    _notifyProgress(localId);

    if (ourStatus == DownloadStatus.completed) {
      _onTaskComplete(localId, msg.id);
    } else if (ourStatus == DownloadStatus.failed) {
      for (final cb in onError) { cb(_tasks[localId]!, 'Download failed'); }
    }
  }

  Future<void> _pollFlutterTasks() async {
    try {
      final raw = await FlutterDownloader.loadTasks();
      if (raw == null) return;
      for (final t in raw) {
        final localId = _flutterIdToLocalId[t.taskId];
        if (localId == null) continue;
        final task = _tasks[localId];
        if (task == null) continue;

        final ourStatus = switch (t.status) {
          DownloadTaskStatus.undefined => DownloadStatus.pending,
          DownloadTaskStatus.enqueued => DownloadStatus.pending,
          DownloadTaskStatus.running => DownloadStatus.downloading,
          DownloadTaskStatus.complete => DownloadStatus.completed,
          DownloadTaskStatus.failed => DownloadStatus.failed,
          DownloadTaskStatus.canceled => DownloadStatus.cancelled,
          DownloadTaskStatus.paused => DownloadStatus.pending,
        };

        _tasks[localId] = task.copyWith(
          status: ourStatus,
          progress: t.progress / 100.0,
          receivedBytes: task.totalBytes != null && task.totalBytes! > 0
              ? ((t.progress / 100.0) * task.totalBytes!).round()
              : 0,
        );
        _notifyProgress(localId);

        if (ourStatus == DownloadStatus.completed && task.status != DownloadStatus.completed) {
          _onTaskComplete(localId, t.taskId);
        } else if (ourStatus == DownloadStatus.failed && task.status != DownloadStatus.failed) {
          for (final cb in onError) { cb(_tasks[localId]!, 'Download failed'); }
        }
      }
    } catch (_) {}
  }

  void _notifyProgress(String id) {
    final now = DateTime.now();
    if (_lastNotifyTime == null || now.difference(_lastNotifyTime!) >= const Duration(milliseconds: 100)) {
      _lastNotifyTime = now;
      for (final cb in onProgress) { cb(_tasks[id]!); }
    }
  }

  Future<void> _onTaskComplete(String localId, String flutterId) async {
    final completed = _tasks[localId]!.copyWith(
      status: DownloadStatus.completed,
      progress: 1.0,
    );
    _tasks[localId] = completed;
    _flutterIdToLocalId.remove(flutterId);
    Logger.i('DownloadService', 'Completed: ${completed.savePath.split('/').last}');
    for (final cb in onComplete) { cb(completed); }
  }

  Future<String> getSaveDir() async {
    if (Platform.isAndroid) {
      try {
        final dir = Directory('/storage/emulated/0/Download/MediaDownloader');
        if (!await dir.exists()) await dir.create(recursive: true);
        final test = File('${dir.path}/.test');
        await test.writeAsString('');
        await test.delete();
        return dir.path;
      } catch (_) {
        Logger.w('DownloadService', 'Direct path blocked, using external storage dir');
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

  void reorderTasks(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex--;
    final item = _taskOrder.removeAt(oldIndex);
    _taskOrder.insert(newIndex, item);
  }

  Future<DownloadTask> startDownload(
    MediaInfo media,
    StreamOption option, {
    bool resume = false,
    String? existingPath,
    int existingBytes = 0,
    bool convertToMp3 = false,
  }) async {
    final id = 'bg_${_nextId()}';
    final ext = option.container ?? 'mp4';
    final fileName = _sanitizeFileName(media.title, ext);
    String savePath;

    try {
      final saveDir = await getSaveDir();
      savePath = existingPath ?? '$saveDir/$fileName';
    } catch (e) {
      final failed = DownloadTask(
        id: id,
        url: option.url,
        title: media.title,
        streamOption: option,
        savePath: '/tmp/$fileName',
        status: DownloadStatus.failed,
        errorMessage: 'Storage error: $e',
      );
      _tasks[id] = failed;
      for (final cb in onError) { cb(failed, e.toString()); }
      return failed;
    }

    final task = DownloadTask(
      id: id,
      url: option.url,
      title: media.title,
      streamOption: option,
      savePath: savePath,
      totalBytes: option.sizeBytes,
    );
    _tasks[id] = task;
    _taskOrder.add(id);
    for (final cb in onProgress) { cb(task); }

    Logger.i('DownloadService', 'Starting background: $fileName (${option.label})');

    try {
      final flutterId = await FlutterDownloader.enqueue(
        url: option.url,
        savedDir: savePath.substring(0, savePath.lastIndexOf('/')),
        fileName: fileName,
        showNotification: true,
        openFileFromNotification: true,
        headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
      );
      if (flutterId != null) {
        _flutterIdToLocalId[flutterId] = id;
      }
    } catch (e) {
      final failed = task.copyWith(
        status: DownloadStatus.failed,
        errorMessage: 'Enqueue error: $e',
      );
      _tasks[id] = failed;
      for (final cb in onError) { cb(failed, e.toString()); }
      return failed;
    }

    return _tasks[id]!;
  }

  void cancelTask(String id) {
    final task = _tasks[id];
    if (task == null) return;
    final flutterId = _flutterIdToLocalId.entries
        .firstWhere((e) => e.value == id, orElse: () => MapEntry('', ''))
        .key;
    if (flutterId.isNotEmpty) {
      FlutterDownloader.cancel(taskId: flutterId);
    }
    _tasks[id] = task.copyWith(status: DownloadStatus.cancelled);
    for (final cb in onProgress) { cb(_tasks[id]!); }
  }

  void retryTask(String id) {
    final task = _tasks[id];
    if (task == null || task.status != DownloadStatus.failed) return;
    final flutterId = _flutterIdToLocalId.entries
        .firstWhere((e) => e.value == id, orElse: () => MapEntry('', ''))
        .key;
    if (flutterId.isNotEmpty) {
      _flutterIdToLocalId.remove(flutterId);
    }
    final partialFile = File(task.savePath);
    final existingBytes = partialFile.existsSync() ? partialFile.lengthSync() : 0;
    _tasks.remove(id);
    startDownload(
      MediaInfo(
        url: task.url,
        title: task.title,
        source: MediaSource.other,
      ),
      task.streamOption,
      resume: existingBytes > 0,
      existingPath: task.savePath,
      existingBytes: existingBytes,
    );
  }

  Future<String?> downloadThumbnail(String url, String saveDir, String title) async {
    if (url.isEmpty) return null;
    try {
      final response = await Dio().get(url, options: Options(responseType: ResponseType.bytes));
      if (response.statusCode == 200) {
        final ext = url.endsWith('.png') ? 'png' : 'jpg';
        final fileName = _sanitizeFileName('${title}_thumbnail', ext);
        final path = '$saveDir/$fileName';
        await File(path).writeAsBytes(response.data);
        Logger.i('DownloadService', 'Thumbnail saved: $fileName');
        return path;
      }
    } catch (e) {
      Logger.e('DownloadService', 'Thumbnail download failed', e);
    }
    return null;
  }

  void dispose() {
    _callbackSub?.cancel();
    _pollTimer?.cancel();
    _tasks.clear();
    _taskOrder.clear();
    _flutterIdToLocalId.clear();
    onProgress.clear();
    onComplete.clear();
    onError.clear();
  }
}
