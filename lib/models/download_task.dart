import 'media_info.dart';

enum DownloadStatus { pending, downloading, converting, completed, failed, cancelled }

class DownloadTask {
  final String id;
  final String url;
  final String title;
  final StreamOption streamOption;
  final String savePath;
  final DownloadStatus status;
  final double progress;
  final int? totalBytes;
  final int receivedBytes;
  final int? speedBytesPerSec;
  final List<int> speedHistory;
  final String? errorMessage;

  const DownloadTask({
    required this.id,
    required this.url,
    required this.title,
    required this.streamOption,
    required this.savePath,
    this.status = DownloadStatus.pending,
    this.progress = 0.0,
    this.totalBytes,
    this.receivedBytes = 0,
    this.speedBytesPerSec,
    this.speedHistory = const [],
    this.errorMessage,
  });

  String get speedFormatted {
    if (speedBytesPerSec == null || speedBytesPerSec! <= 0) return '';
    final s = speedBytesPerSec!;
    if (s < 1024) return '$s B/s';
    if (s < 1024 * 1024) return '${(s / 1024).toStringAsFixed(1)} KB/s';
    return '${(s / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }

  DownloadTask copyWith({
    String? savePath,
    DownloadStatus? status,
    double? progress,
    int? totalBytes,
    int? receivedBytes,
    int? speedBytesPerSec,
    List<int>? speedHistory,
    String? errorMessage,
  }) {
    return DownloadTask(
      id: id,
      url: url,
      title: title,
      streamOption: streamOption,
      savePath: savePath ?? this.savePath,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      totalBytes: totalBytes ?? this.totalBytes,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      speedHistory: speedHistory ?? this.speedHistory,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
