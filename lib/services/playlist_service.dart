import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../core/logger.dart';
import '../models/media_info.dart';
import 'extraction_service.dart';

class PlaylistService {
  final YoutubeExplode _yt = YoutubeExplode();
  final ExtractionService _extraction;

  PlaylistService(this._extraction);

  Future<MediaInfo> getPlaylistInfo(String url) async {
    final playlist = await _yt.playlists.get(url);
    Logger.i('PlaylistService', 'Playlist: ${playlist.title}');
    return MediaInfo.playlistStub(
      url: url,
      title: playlist.title,
      author: playlist.author,
    );
  }

  Future<List<MediaInfo>> getPlaylistVideos(String url) async {
    final playlist = await _yt.playlists.get(url);
    final videos = <MediaInfo>[];
    await for (final video in _yt.playlists.getVideos(playlist.id)) {
      try {
        final videoUrl = 'https://youtube.com/watch?v=${video.id}';
        final info = await _extraction.extract(videoUrl);
        videos.add(info);
      } catch (e, st) {
        Logger.e('PlaylistService', 'Failed to extract ${video.id}', e, st);
        // Continue with next video instead of failing entirely
        videos.add(MediaInfo(
          url: 'https://youtube.com/watch?v=${video.id}',
          title: video.title,
          author: video.author,
          source: MediaSource.youtube,
        ));
      }
    }
    Logger.i('PlaylistService', 'Extracted ${videos.length} videos');
    return videos;
  }

  void dispose() {
    _yt.close();
  }
}
