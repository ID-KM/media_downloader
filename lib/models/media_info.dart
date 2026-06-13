import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

enum MediaSource { youtube, other }

class StreamOption {
  final String label;
  final String url;
  final String? container;
  final int? sizeBytes;
  final int? bitrate;
  final String? qualityLabel;
  final int? width;
  final int? height;

  const StreamOption({
    required this.label,
    required this.url,
    this.container,
    this.sizeBytes,
    this.bitrate,
    this.qualityLabel,
    this.width,
    this.height,
  });
}

class MediaInfo {
  final String url;
  final String title;
  final String? author;
  final Duration? duration;
  final String? thumbnailUrl;
  final MediaSource source;
  final List<StreamOption> audioStreams;
  final List<StreamOption> videoStreams;
  final List<StreamOption> muxedStreams;
  final bool isPlaylist;
  final String? playlistTitle;

  const MediaInfo({
    required this.url,
    required this.title,
    this.author,
    this.duration,
    this.thumbnailUrl,
    required this.source,
    this.audioStreams = const [],
    this.videoStreams = const [],
    this.muxedStreams = const [],
    this.isPlaylist = false,
    this.playlistTitle,
  });

  bool get hasAudio => audioStreams.isNotEmpty;
  bool get hasVideo => videoStreams.isNotEmpty || muxedStreams.isNotEmpty;

  static MediaInfo fromYoutubeVideo(
    yt.Video video,
    yt.StreamManifest manifest,
    String url,
  ) {
    final audio = manifest.audioOnly.map((s) => StreamOption(
      label: '${(s.bitrate.bitsPerSecond ~/ 1000)}kbps ${s.container}',
      url: s.url.toString(),
      container: s.container.name,
      sizeBytes: s.size.totalBytes,
      bitrate: s.bitrate.bitsPerSecond,
    )).toList();

    final videoOnly = manifest.videoOnly.map((s) => StreamOption(
      label: '${s.qualityLabel} ${s.container}',
      url: s.url.toString(),
      container: s.container.name,
      sizeBytes: s.size.totalBytes,
      qualityLabel: s.qualityLabel,
      width: s.videoResolution.width,
      height: s.videoResolution.height,
    )).toList();

    final muxed = manifest.muxed.map((s) => StreamOption(
      label: '${s.qualityLabel} ${s.container}',
      url: s.url.toString(),
      container: s.container.name,
      sizeBytes: s.size.totalBytes,
      qualityLabel: s.qualityLabel,
      width: s.videoResolution.width,
      height: s.videoResolution.height,
    )).toList();

    return MediaInfo(
      url: url,
      title: video.title,
      author: video.author,
      duration: video.duration,
      thumbnailUrl: video.thumbnails.mediumResUrl,
      source: MediaSource.youtube,
      audioStreams: audio,
      videoStreams: videoOnly,
      muxedStreams: muxed,
    );
  }

  static MediaInfo playlistStub({
    required String url,
    required String title,
    String? thumbnailUrl,
    String? author,
  }) {
    return MediaInfo(
      url: url,
      title: title,
      author: author,
      thumbnailUrl: thumbnailUrl,
      source: MediaSource.youtube,
      isPlaylist: true,
      playlistTitle: title,
    );
  }
}
