import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/logger.dart';
import '../../models/media_info.dart';

class InstagramExtractor {
  Future<MediaInfo> extract(String url) async {
    try {
      return await _extractViaEmbed(url);
    } catch (e) {
      Logger.w('InstagramExtractor', 'Embed failed, trying API: $e');
      return await _extractViaApi(url);
    }
  }

  Future<MediaInfo> _extractViaEmbed(String url) async {
    final uri = Uri.parse(url);
    final embedUrl = 'https://www.instagram.com${uri.path}embed/captioned/';
    final response = await http.get(
      Uri.parse(embedUrl),
      headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Instagram embed: HTTP ${response.statusCode}');
    }

    final body = response.body;
    final title = _ogTag(body, 'og:title') ?? _ogTag(body, 'twitter:title') ?? 'Untitled Instagram';

    final videoUrl = _ogTag(body, 'og:video')
        ?? _ogTag(body, 'og:video:url')
        ?? _findVideoUrl(body);

    final streams = <StreamOption>[];
    if (videoUrl != null) {
      streams.add(StreamOption(
        label: 'HD Video',
        url: videoUrl,
        container: 'mp4',
      ));
    }

    if (streams.isEmpty) {
      throw Exception('Instagram: no downloadable video found');
    }

    return MediaInfo(
      url: url,
      title: title,
      thumbnailUrl: _ogTag(body, 'og:image'),
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  Future<MediaInfo> _extractViaApi(String url) async {
    final uri = Uri.parse(url);
    final apiUrl = 'https://www.instagram.com${uri.path}?__a=1';
    final response = await http.get(
      Uri.parse(apiUrl),
      headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Instagram API: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body);
    final items = data['items'] as List? ?? [];
    if (items.isEmpty) {
      final graphql = data['graphql'] as Map<String, dynamic>?;
      if (graphql != null) {
        return _parseGraphqlResponse(graphql, url);
      }
      throw Exception('Instagram: no media found');
    }

    final item = items[0] as Map<String, dynamic>;
    final code = uri.pathSegments.last;
    final caption = _getCaption(item) ?? 'Instagram $code';

    final streams = <StreamOption>[];
    final videoVersions = item['video_versions'] as List? ?? [];
    if (videoVersions.isNotEmpty) {
      videoVersions.sort((a, b) => (b['height'] as int? ?? 0).compareTo(a['height'] as int? ?? 0));
      for (final v in videoVersions) {
        final videoUrl = v['url'] as String?;
        if (videoUrl != null) {
          streams.add(StreamOption(
            label: '${v['height'] ?? 'HD'}p',
            url: videoUrl,
            container: 'mp4',
          ));
        }
      }
    }

    if (streams.isEmpty) {
      throw Exception('Instagram: no video found in API response');
    }

    return MediaInfo(
      url: url,
      title: caption,
      thumbnailUrl: item['image_versions2']?['candidates']?[0]?['url'] as String?,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  MediaInfo _parseGraphqlResponse(Map<String, dynamic> graphql, String url) {
    final shortcodeMedia = graphql['shortcode_media'] as Map<String, dynamic>?;
    if (shortcodeMedia == null) throw Exception('Instagram: no media in GraphQL response');

    final code = shortcodeMedia['shortcode'] as String? ?? 'instagram';
    final caption = _getGraphqlCaption(shortcodeMedia) ?? 'Instagram $code';

    final streams = <StreamOption>[];
    final videoUrl = shortcodeMedia['video_url'] as String?;
    if (videoUrl != null) {
      streams.add(StreamOption(
        label: 'HD Video',
        url: videoUrl,
        container: 'mp4',
      ));
    }

    if (streams.isEmpty) {
      throw Exception('Instagram: no video in GraphQL response');
    }

    return MediaInfo(
      url: url,
      title: caption,
      thumbnailUrl: shortcodeMedia['display_url'] as String?,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  String? _getCaption(Map<String, dynamic> item) {
    final caption = item['caption'] as Map<String, dynamic>?;
    if (caption != null) {
      return caption['text'] as String?;
    }
    return null;
  }

  String? _getGraphqlCaption(Map<String, dynamic> media) {
    final edgeMediaToCaption = media['edge_media_to_caption'] as Map<String, dynamic>?;
    if (edgeMediaToCaption == null) return null;
    final edges = edgeMediaToCaption['edges'] as List? ?? [];
    if (edges.isNotEmpty) {
      final node = edges[0] as Map<String, dynamic>?;
      return node?['node']?['text'] as String?;
    }
    return null;
  }

  String? _ogTag(String html, String property) {
    final escaped = RegExp.escape(property);
    final match = RegExp(
      '<meta\\s+[^>]*property="$escaped"[^>]+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(html);
    if (match != null) return match.group(1);

    final match2 = RegExp(
      '<meta\\s+[^>]*content="([^"]+)"[^>]+property="$escaped"',
      caseSensitive: false,
    ).firstMatch(html);
    return match2?.group(1);
  }

  String? _findVideoUrl(String html) {
    final scriptMatch = RegExp(r'<script[^>]*type="application\/ld\+json"[^>]*>(.*?)</script>')
        .firstMatch(html);
    if (scriptMatch != null) {
      try {
        final data = jsonDecode(scriptMatch.group(1)!) as Map<String, dynamic>;
        final video = data['video'] as Map<String, dynamic>?;
        if (video != null) {
          final contentUrl = video['contentUrl'] as String?;
          if (contentUrl != null) return contentUrl;
        }
      } catch (e) {
        Logger.w('InstagramExtractor', 'Failed to parse JSON-LD: $e');
      }
    }

    final videoMatch = RegExp("https?://[^\"']+\\.cdninstagram\\.com[^\"']*\\.mp4[^\"']*")
        .firstMatch(html);
    if (videoMatch != null) return videoMatch.group(0);

    return null;
  }
}
