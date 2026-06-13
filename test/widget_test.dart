import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader/core/logger.dart';
import 'package:media_downloader/models/media_info.dart';
import 'package:media_downloader/models/download_task.dart';
import 'package:media_downloader/services/permission_service.dart';

void main() {
  group('Logger', () {
    test('log formats correctly without error', () {
      Logger.d('Test', 'debug message');
      Logger.i('Test', 'info message');
      Logger.w('Test', 'warn message');
      Logger.e('Test', 'error message');
    });
  });

  group('MediaInfo', () {
    test('creates media info with correct defaults', () {
      final info = MediaInfo(
        url: 'https://example.com/video',
        title: 'Test Video',
        author: 'Test Author',
        duration: const Duration(seconds: 120),
        thumbnailUrl: 'https://example.com/thumb.jpg',
        source: MediaSource.youtube,
        audioStreams: [
          const StreamOption(label: '128kbps mp4', url: 'https://example.com/audio'),
        ],
      );

      expect(info.url, 'https://example.com/video');
      expect(info.hasAudio, true);
      expect(info.hasVideo, false);
      expect(info.isPlaylist, false);
    });

    test('creates playlist stub correctly', () {
      final info = MediaInfo.playlistStub(
        url: 'https://youtube.com/playlist?list=abc',
        title: 'My Playlist',
        author: 'Creator',
      );
      expect(info.isPlaylist, true);
      expect(info.playlistTitle, 'My Playlist');
    });

    test('detects video availability through muxed streams', () {
      final info = MediaInfo(
        url: 'https://example.com/video',
        title: 'Test',
        source: MediaSource.other,
        muxedStreams: [
          const StreamOption(label: '720p mp4', url: 'https://example.com/video.mp4'),
        ],
      );
      expect(info.hasVideo, true);
    });
  });

  group('DownloadTask', () {
    test('creates with defaults', () {
      final task = DownloadTask(
        id: 'task_1',
        url: 'https://example.com/video.mp4',
        title: 'Test Video',
        streamOption: const StreamOption(label: '720p', url: 'https://example.com/video.mp4'),
        savePath: '/storage/test/video.mp4',
      );
      expect(task.status, DownloadStatus.pending);
      expect(task.progress, 0.0);
    });

    test('copyWith updates correctly', () {
      final task = DownloadTask(
        id: 'task_1',
        url: 'https://example.com/video.mp4',
        title: 'Test',
        streamOption: const StreamOption(label: '720p', url: 'https://example.com/video.mp4'),
        savePath: '/test.mp4',
      );
      final updated = task.copyWith(
        status: DownloadStatus.downloading,
        progress: 0.5,
        receivedBytes: 500,
        totalBytes: 1000,
      );
      expect(updated.status, DownloadStatus.downloading);
      expect(updated.progress, 0.5);
      expect(updated.receivedBytes, 500);
    });

    test('copyWith preserves original when called with nulls', () {
      final task = DownloadTask(
        id: 'task_1',
        url: 'https://example.com/video.mp4',
        title: 'Test',
        streamOption: const StreamOption(label: '720p', url: 'https://example.com/video.mp4'),
        savePath: '/test.mp4',
        status: DownloadStatus.completed,
        progress: 1.0,
      );
      final updated = task.copyWith();
      expect(updated.status, DownloadStatus.completed);
      expect(updated.progress, 1.0);
    });
  });

  group('StreamOption', () {
    test('creates with all fields', () {
      final option = const StreamOption(
        label: '1080p mp4',
        url: 'https://example.com/video.mp4',
        container: 'mp4',
        sizeBytes: 1000000,
        bitrate: 2000000,
        qualityLabel: '1080p',
      );
      expect(option.label, '1080p mp4');
      expect(option.bitrate, 2000000);
      expect(option.sizeBytes, 1000000);
    });
  });

  group('PermissionService', () {
    test('is singleton', () {
      final a = PermissionService();
      final b = PermissionService();
      expect(identical(a, b), true);
    });
  });



  group('DownloadTask status transitions', () {
    test('pending to downloading', () {
      final task = DownloadTask(
        id: 't1',
        url: 'url',
        title: 't',
        streamOption: const StreamOption(label: 'a', url: 'u'),
        savePath: '/p',
      );
      final t2 = task.copyWith(status: DownloadStatus.downloading, progress: 0.5);
      expect(t2.status, DownloadStatus.downloading);
      expect(t2.progress, 0.5);
    });

    test('downloading to completed', () {
      final task = DownloadTask(
        id: 't1',
        url: 'url',
        title: 't',
        streamOption: const StreamOption(label: 'a', url: 'u'),
        savePath: '/p',
        status: DownloadStatus.downloading,
        progress: 0.5,
      );
      final t2 = task.copyWith(status: DownloadStatus.completed, progress: 1.0);
      expect(t2.status, DownloadStatus.completed);
    });

    test('downloading to failed', () {
      final task = DownloadTask(
        id: 't1',
        url: 'url',
        title: 't',
        streamOption: const StreamOption(label: 'a', url: 'u'),
        savePath: '/p',
        status: DownloadStatus.downloading,
      );
      final t2 = task.copyWith(status: DownloadStatus.failed, errorMessage: 'err');
      expect(t2.status, DownloadStatus.failed);
      expect(t2.errorMessage, 'err');
    });
  });
}
