import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import '../core/logger.dart';
import '../models/media_info.dart';
import 'extractors/vimeo_extractor.dart';
import 'extractors/dailymotion_extractor.dart';
import 'extractors/instagram_extractor.dart';
import 'extractors/tiktok_extractor.dart';
import 'extractors/facebook_extractor.dart';

class _CookieHttpClient extends YoutubeHttpClient {
  _CookieHttpClient() : super();

  @override
  Map<String, String> get headers {
    final base = Map<String, String>.from(YoutubeHttpClient.defaultHeaders);
    final saved = _savedCookies;
    if (saved.isNotEmpty) {
      base['cookie'] = saved;
    }
    return base;
  }

  static String _savedCookies = '';

  static void updateCookies(String cookies) {
    _savedCookies = cookies;
  }
}

class ExtractionService {
  YoutubeExplode? _yt;
  final VimeoExtractor _vimeo = VimeoExtractor();
  final DailymotionExtractor _dailymotion = DailymotionExtractor();
  final InstagramExtractor _instagram = InstagramExtractor();
  final TiktokExtractor _tiktok = TiktokExtractor();
  final FacebookExtractor _facebook = FacebookExtractor();

  YoutubeExplode get _client {
    _yt ??= YoutubeExplode(httpClient: _CookieHttpClient());
    return _yt!;
  }

  Future<void> loadCookies() async {
    final prefs = await SharedPreferences.getInstance();
    final cookies = prefs.getString('youtube_cookies') ?? '';
    _CookieHttpClient.updateCookies(cookies);
    if (_yt != null) {
      _yt!.close();
      _yt = YoutubeExplode(httpClient: _CookieHttpClient());
    }
  }

  void setCookies(String cookies) {
    _CookieHttpClient.updateCookies(cookies);
    if (_yt != null) {
      _yt!.close();
      _yt = YoutubeExplode(httpClient: _CookieHttpClient());
    }
  }

  Future<MediaInfo> extract(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasAuthority) {
      throw ArgumentError('Invalid URL: $url');
    }

    final host = uri.host.replaceAll('www.', '');
    Logger.i('ExtractionService', 'Extracting from $host: $url');

    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return _extractYoutube(url);
    }
    if (host.contains('vimeo.com')) {
      return _vimeo.extract(url);
    }
    if (host.contains('dailymotion.com')) {
      return _dailymotion.extract(url);
    }
    if (host.contains('instagram.com')) {
      return _instagram.extract(url);
    }
    if (host.contains('tiktok.com')) {
      return _tiktok.extract(url);
    }
    if (host.contains('facebook.com') || host.contains('fb.watch') || host.contains('fb.com')) {
      return _facebook.extract(url);
    }

    return _extractGeneric(url, uri);
  }

  Future<MediaInfo> _extractYoutube(String url) async {
    try {
      if (Uri.tryParse(url)?.pathSegments.contains('playlist') ?? false) {
        final playlist = await _client.playlists.get(url);
        return MediaInfo.playlistStub(
          url: url,
          title: playlist.title,
          author: playlist.author,
          thumbnailUrl: null,
        );
      }

      final video = await _client.videos.get(url);
      final manifest = await _client.videos.streams.getManifest(url);
      return MediaInfo.fromYoutubeVideo(video, manifest, url);
    } catch (e, st) {
      Logger.e('ExtractionService', 'YouTube extraction failed: $url', e, st);
      rethrow;
    }
  }

  Future<MediaInfo> _extractGeneric(String url, Uri uri) async {
    try {
      final response = await http.get(
        uri,
        headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode} for $url');
      }

      final doc = html_parser.parse(response.body);
      final title = doc.querySelector('title')?.text ?? url;

      final videoTags = doc.querySelectorAll('video source, video');
      final audioTags = doc.querySelectorAll('audio source, audio');

      final streams = <StreamOption>[];

      for (final tag in videoTags) {
        final src = tag.attributes['src'];
        if (src != null && src.startsWith('http')) {
          streams.add(StreamOption(label: 'Video', url: src));
        }
      }

      for (final tag in audioTags) {
        final src = tag.attributes['src'];
        if (src != null && src.startsWith('http')) {
          streams.add(StreamOption(label: 'Audio', url: src));
        }
      }

      if (streams.isEmpty) {
        throw Exception('No downloadable media found at $url');
      }

      return MediaInfo(
        url: url,
        title: title.trim(),
        source: MediaSource.other,
        muxedStreams: streams,
      );
    } catch (e, st) {
      Logger.e('ExtractionService', 'Generic extraction failed: $url', e, st);
      rethrow;
    }
  }

  void dispose() {
    _yt?.close();
    _yt = null;
  }
}
