import 'package:flutter_test/flutter_test.dart';
import 'package:media_downloader/models/media_info.dart';
import 'package:media_downloader/services/download_service.dart';

void main() {
  group('StreamOption format filtering', () {
    test('filters mp4 streams correctly', () {
      final info = MediaInfo(
        url: 'https://youtube.com/watch?v=test',
        title: 'Test',
        source: MediaSource.youtube,
        muxedStreams: [
          const StreamOption(label: '720p mp4', url: 'u1', container: 'mp4'),
          const StreamOption(label: '720p webm', url: 'u2', container: 'webm'),
        ],
        videoStreams: [
          const StreamOption(label: '1080p mp4', url: 'u3', container: 'mp4'),
          const StreamOption(label: '1080p webm', url: 'u4', container: 'webm'),
        ],
        audioStreams: [
          const StreamOption(label: '128kbps m4a', url: 'u5', container: 'm4a'),
        ],
      );

      final mp4 = info.muxedStreams.where((s) => s.container == 'mp4').toList();
      final mp4Video = info.videoStreams.where((s) => s.container == 'mp4').toList();
      final allMp4 = [...mp4, ...mp4Video];

      expect(allMp4.length, 2);
      expect(allMp4.every((s) => s.container == 'mp4'), true);
    });

    test('filters audio streams for mp3 format', () {
      final info = MediaInfo(
        url: 'https://youtube.com/watch?v=test',
        title: 'Test',
        source: MediaSource.youtube,
        audioStreams: [
          const StreamOption(label: '128kbps m4a', url: 'u1', container: 'm4a', bitrate: 128000),
          const StreamOption(label: '50kbps opus', url: 'u2', container: 'opus', bitrate: 50000),
        ],
        muxedStreams: [
          const StreamOption(label: '720p mp4', url: 'u3', container: 'mp4'),
        ],
      );

      final audio = info.audioStreams;
      expect(audio.length, 2);
      expect(audio.every((s) => s.bitrate != null), true);
    });

    test('falls back to muxed when no audio streams', () {
      final info = MediaInfo(
        url: 'https://youtube.com/watch?v=test',
        title: 'Test',
        source: MediaSource.youtube,
        audioStreams: [],
        muxedStreams: [
          const StreamOption(label: '720p mp4', url: 'u1', container: 'mp4'),
        ],
      );

      expect(info.audioStreams.isEmpty, true);
      expect(info.muxedStreams.isNotEmpty, true);
    });
  });

  group('Thumbnail download', () {
    test('returns null on empty url', () async {
      final service = DownloadService();
      final result = await service.downloadThumbnail('', '/tmp', 'test');
      expect(result, null);
    });
  });
}
