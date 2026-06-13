import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/logger.dart';
import '../../models/media_info.dart';

class TiktokExtractor {
  Future<MediaInfo> extract(String url) async {
    final videoId = _extractVideoId(url);
    if (videoId == null) {
      throw Exception('TikTok: could not extract video ID from URL');
    }

    try {
      return await _extractViaOembed(url);
    } catch (e) {
      Logger.w('TiktokExtractor', 'oEmbed failed, trying API: $e');
      return await _extractViaApi(videoId, url);
    }
  }

  String? _extractVideoId(String url) {
    final patterns = [
      RegExp(r'tiktok\.com/@[\w.-]+/video/(\d+)'),
      RegExp(r'tiktok\.com/v/(\d+)'),
      RegExp(r'vm\.tiktok\.com/(\w+)'),
    ];
    for (final p in patterns) {
      final match = p.firstMatch(url);
      if (match != null) return match.group(1);
    }
    return null;
  }

  Future<MediaInfo> _extractViaOembed(String url) async {
    final oembedUrl = 'https://www.tiktok.com/oembed?url=${Uri.encodeComponent(url)}';
    final response = await http.get(
      Uri.parse(oembedUrl),
      headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw Exception('TikTok oEmbed: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final title = data['title'] as String? ?? _extractAuthorTitle(data);
    final thumbnail = data['thumbnail_url'] as String?;
    final author = data['author_name'] as String?;

    final streams = <StreamOption>[];

    final directUrl = _findVideoInOembed(data);
    if (directUrl != null) {
      streams.add(StreamOption(
        label: 'Video',
        url: directUrl,
        container: 'mp4',
      ));
    }

    if (streams.isEmpty) {
      throw Exception('TikTok: no video URL in oEmbed');
    }

    return MediaInfo(
      url: url,
      title: title,
      author: author,
      thumbnailUrl: thumbnail,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  Future<MediaInfo> _extractViaApi(String videoId, String originalUrl) async {
    const apiUrl = 'https://api16-normal-c-useast1a.tiktokv.com/aweme/v1/feed/';
    final response = await http.get(
      Uri.parse('$apiUrl?aweme_id=$videoId&version_code=262&language=en'),
      headers: {
        'User-Agent': 'com.zhiliaoapp.musically/262 (Linux; U; Android 14; en_US)',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode != 200) {
      throw Exception('TikTok API: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final awemeList = data['aweme_list'] as List? ?? [];
    if (awemeList.isEmpty) {
      throw Exception('TikTok: no video in API response');
    }

    final item = awemeList[0] as Map<String, dynamic>;
    final desc = item['desc'] as String? ?? 'TikTok Video';
    final author = item['author']?['nickname'] as String?;
    final thumbnail = item['video']?['cover']?['url_list']?[0] as String?;

    final streams = <StreamOption>[];
    final playAddr = item['video']?['play_addr'] as Map<String, dynamic>?;
    if (playAddr != null) {
      final urls = playAddr['url_list'] as List? ?? [];
      for (final u in urls) {
        final urlStr = u as String?;
        if (urlStr != null && urlStr.isNotEmpty) {
          streams.add(StreamOption(
            label: 'HD Video',
            url: urlStr,
            container: 'mp4',
          ));
          break;
        }
      }
    }

    final downloadAddr = item['video']?['download_addr'] as Map<String, dynamic>?;
    if (streams.isEmpty && downloadAddr != null) {
      final urls = downloadAddr['url_list'] as List? ?? [];
      for (final u in urls) {
        final urlStr = u as String?;
        if (urlStr != null && urlStr.isNotEmpty) {
          streams.add(StreamOption(
            label: 'Download',
            url: urlStr,
            container: 'mp4',
          ));
          break;
        }
      }
    }

    if (streams.isEmpty) {
      throw Exception('TikTok: no video URL found');
    }

    return MediaInfo(
      url: originalUrl,
      title: desc,
      author: author,
      thumbnailUrl: thumbnail,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  String _extractAuthorTitle(Map<String, dynamic> data) {
    final author = data['author_name'] as String? ?? 'TikTok';
    return '$author on TikTok';
  }

  String? _findVideoInOembed(Map<String, dynamic> data) {
    final videoUrl = data['thumbnail_url'] as String?;
    if (videoUrl != null && videoUrl.contains('.tiktokcdn.com')) {
      final baseUrl = videoUrl.replaceAll(RegExp(r'_p[xi]\d+.*$'), '');
      return '${baseUrl}.mp4';
    }
    final html = data['html'] as String?;
    if (html == null) return null;
    final match = RegExp(r'https://[^"]+\.tiktokcdn\.com[^"]*\.mp4[^"]*').firstMatch(html);
    return match?.group(0);
  }
}
