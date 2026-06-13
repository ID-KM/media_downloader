import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/logger.dart';
import '../../models/media_info.dart';

class FacebookExtractor {
  Future<MediaInfo> extract(String url) async {
    final uri = Uri.parse(url);
    final response = await http.get(
      uri,
      headers: {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
      },
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Facebook: HTTP ${response.statusCode}');
    }

    final body = response.body;
    final title = _metaContent(body, 'og:title') ?? 'Untitled Facebook Video';
    final thumbnail = _metaContent(body, 'og:image');
    final videoUrl = _metaContent(body, 'og:video')
        ?? _metaContent(body, 'og:video:url')
        ?? _findVideoInJson(body);

    final streams = <StreamOption>[];
    if (videoUrl != null) {
      streams.add(StreamOption(
        label: 'SD Video',
        url: videoUrl,
        container: 'mp4',
      ));
    }

    if (streams.isEmpty) {
      final hdUrl = _findHdSource(body);
      if (hdUrl != null) {
        streams.add(StreamOption(
          label: 'HD Video',
          url: hdUrl,
          container: 'mp4',
        ));
      }
    }

    if (streams.isEmpty) {
      throw Exception('Facebook: no downloadable video found');
    }

    return MediaInfo(
      url: url,
      title: title,
      thumbnailUrl: thumbnail,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  String? _metaContent(String html, String property) {
    final escaped = RegExp.escape(property);
    final re1 = RegExp(
      '<meta\\s+[^>]*property="$escaped"[^>]+content="([^"]+)"',
      caseSensitive: false,
    );
    final m1 = re1.firstMatch(html);
    if (m1 != null) return m1.group(1);

    final re2 = RegExp(
      '<meta\\s+[^>]*content="([^"]+)"[^>]+property="$escaped"',
      caseSensitive: false,
    );
    return re2.firstMatch(html)?.group(1);
  }

  String? _findVideoInJson(String html) {
    final match = RegExp(r'<script[^>]*type="application\/ld\+json"[^>]*>(.*?)</script>', dotAll: true)
        .firstMatch(html);
    if (match == null) return null;
    try {
      final data = jsonDecode(match.group(1)!) as Map<String, dynamic>;
      if (data['@type'] == 'VideoObject') {
        return data['contentUrl'] as String?;
      }
      final item = (data['@graph'] as List<dynamic>?)?.firstWhere(
        (e) => e is Map && e['@type'] == 'VideoObject',
        orElse: () => null,
      );
      if (item != null) {
        return (item as Map)['contentUrl'] as String?;
      }
    } catch (e) {
      Logger.w('FacebookExtractor', 'JSON-LD parse failed: $e');
    }
    return null;
  }

  String? _findHdSource(String html) {
    final match = RegExp(r'browser_native_hd_url":"([^"]+)"').firstMatch(html);
    if (match != null) return match.group(1)!.replaceAll('\\/', '/');
    final sdMatch = RegExp(r'browser_native_sd_url":"([^"]+)"').firstMatch(html);
    if (sdMatch != null) return sdMatch.group(1)!.replaceAll('\\/', '/');
    return null;
  }
}
