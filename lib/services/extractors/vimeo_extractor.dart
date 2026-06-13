import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/logger.dart';
import '../../models/media_info.dart';

class VimeoExtractor {
  Future<MediaInfo> extract(String url) async {
    final uri = Uri.parse(url);
    final response = await http.get(
      uri,
      headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Vimeo: HTTP ${response.statusCode}');
    }

    final body = response.body;
    final title = RegExp(r'<meta\s+property="og:title"\s+content="([^"]+)"')
        .firstMatch(body)
        ?.group(1)
        ?.trim() ?? 'Untitled Vimeo';

    final thumbnail = RegExp(r'<meta\s+property="og:image"\s+content="([^"]+)"')
        .firstMatch(body)
        ?.group(1);

    var configMatch = RegExp(r'var\s+o\s*=\s*({.*?});\s*var\s+')
        .firstMatch(body);
    configMatch ??= RegExp(r'playerConfig"\s*:\s*({.*?}),\s*"')
        .firstMatch(body);

    final streams = <StreamOption>[];
    if (configMatch != null) {
      try {
        final config = jsonDecode(configMatch.group(1)!) as Map<String, dynamic>;
        final request = config['request'] as Map<String, dynamic>?;
        if (request != null) {
          final files = request['files'] as Map<String, dynamic>?;
          if (files != null) {
            final progressive = files['progressive'] as List<dynamic>?;
            if (progressive != null) {
              for (final p in progressive) {
                final src = p['url'] as String?;
                final quality = p['quality'] as String? ?? 'unknown';
                final width = p['width'] as int?;
                final height = p['height'] as int?;
                if (src != null) {
                  streams.add(StreamOption(
                    label: '${quality}p mp4',
                    url: src,
                    container: 'mp4',
                    width: width,
                    height: height,
                  ));
                }
              }
            }
          }
        }
      } catch (e) {
        Logger.w('VimeoExtractor', 'Failed to parse player config: $e');
      }
    }

    if (streams.isEmpty) {
      final hlsMatch = RegExp(r'"hls"\s*:\s*\{[^}]*"url"\s*:\s*"([^"]+)"')
          .firstMatch(body);
      if (hlsMatch != null) {
        streams.add(StreamOption(
          label: 'HLS (adaptive)',
          url: hlsMatch.group(1)!,
          container: 'm3u8',
        ));
      }
    }

    if (streams.isEmpty) {
      throw Exception('Vimeo: no downloadable streams found');
    }

    return MediaInfo(
      url: url,
      title: title,
      thumbnailUrl: thumbnail,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }
}
