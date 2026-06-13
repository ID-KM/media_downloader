import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/media_info.dart';

class DailymotionExtractor {
  Future<MediaInfo> extract(String url) async {
    final videoId = _extractVideoId(url);
    if (videoId == null) {
      throw Exception('Dailymotion: could not extract video ID from $url');
    }

    final apiUrl = 'https://www.dailymotion.com/player/metadata/video/$videoId';
    final response = await http.get(
      Uri.parse(apiUrl),
      headers: {'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36'},
    ).timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('Dailymotion: HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final title = data['title'] as String? ?? 'Untitled Dailymotion';
    final thumbnail = data['thumbnail_url'] as String?;
    final duration = data['duration'] as int?;

    final streams = <StreamOption>[];
    final qualities = data['qualities'] as Map<String, dynamic>?;

    if (qualities != null) {
      for (final entry in qualities.entries) {
        final quality = entry.key;
        final streamsList = entry.value as List<dynamic>?;
        if (streamsList == null) continue;
        for (final s in streamsList) {
          final type = s['type'] as String? ?? '';
          final urlStr = s['url'] as String?;
          if (urlStr != null && !urlStr.contains('manifest')) {
            final isAudio = type.contains('audio');
            final label = isAudio ? '$quality audio' : '${quality}p';
            streams.add(StreamOption(
              label: label,
              url: urlStr,
              container: type.contains('mp4') ? 'mp4' : 'webm',
            ));
          }
        }
      }
    }

    if (streams.isEmpty) {
      throw Exception('Dailymotion: no downloadable streams found');
    }

    return MediaInfo(
      url: url,
      title: title,
      thumbnailUrl: thumbnail,
      duration: duration != null ? Duration(seconds: duration) : null,
      source: MediaSource.other,
      muxedStreams: streams,
    );
  }

  String? _extractVideoId(String url) {
    final regex = RegExp(r'dailymotion\.com/(?:video/|embed/|)([a-zA-Z0-9]+)');
    final match = regex.firstMatch(url);
    return match?.group(1);
  }
}
