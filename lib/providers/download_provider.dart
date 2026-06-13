import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/download_task.dart';
import '../models/media_info.dart';
import '../services/download_service.dart';
import '../services/download_history_service.dart';
import '../services/permission_service.dart';

final downloadServiceProvider = Provider<DownloadService>((ref) {
  final service = DownloadService();
  ref.onDispose(() => service.dispose());
  return service;
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return PermissionService();
});

final downloadHistoryProvider = Provider<DownloadHistoryService>((ref) {
  return DownloadHistoryService();
});

final downloadTasksProvider = StateNotifierProvider<DownloadTasksNotifier, List<DownloadTask>>((ref) {
  final service = ref.watch(downloadServiceProvider);
  final history = ref.watch(downloadHistoryProvider);
  return DownloadTasksNotifier(service, history);
});

class DownloadTasksNotifier extends StateNotifier<List<DownloadTask>> {
  final DownloadService _service;
  final DownloadHistoryService _history;
  List<DownloadTask> _historyTasks = [];

  DownloadTasksNotifier(this._service, this._history) : super([]) {
    _service.onProgress.add((_) => _merge());
    _service.onComplete.add((task) {
      _history.add(task);
      _historyTasks = _buildHistoryTasks();
      _merge();
    });
    _service.onError.add((_, __) => _merge());
    _loadHistory();
  }

  List<DownloadTask> _buildHistoryTasks() {
    return _history.history.map((e) => DownloadTask(
      id: e.id,
      url: e.url,
      title: e.title,
      streamOption: const StreamOption(label: 'history', url: ''),
      savePath: e.savePath,
      status: DownloadStatus.completed,
      progress: 1.0,
      receivedBytes: e.sizeBytes,
      totalBytes: e.sizeBytes,
    )).toList();
  }

  void _loadHistory() {
    _history.load().then((_) {
      _historyTasks = _buildHistoryTasks();
      _merge();
    });
  }

  void _merge() {
    state = [..._service.tasks, ..._historyTasks];
  }

  Future<DownloadTask> startDownload(
    MediaInfo media,
    StreamOption option, {
    bool convertToMp3 = false,
  }) {
    return _service.startDownload(media, option, convertToMp3: convertToMp3);
  }

  void reorderTasks(int oldIndex, int newIndex) {
    _service.reorderTasks(oldIndex, newIndex);
    _merge();
  }

  void cancelTask(String id) {
    _service.cancelTask(id);
    _merge();
  }

  void retryTask(String id) {
    _service.retryTask(id);
    _merge();
  }

  void refreshHistory() {
    _historyTasks = _buildHistoryTasks();
    _merge();
  }

  void startPlaylistDownloads(List<MediaInfo> videos) {
    for (final video in videos) {
      StreamOption? option;
      if (video.audioStreams.isNotEmpty) {
        option = video.audioStreams.first;
      } else if (video.muxedStreams.isNotEmpty) {
        option = video.muxedStreams.first;
      }
      if (option != null) {
        _service.startDownload(video, option);
      }
    }
    _merge();
  }
}
