import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/media_info.dart';
import '../services/extraction_service.dart';
import '../services/playlist_service.dart';

final extractionServiceProvider = Provider<ExtractionService>((ref) {
  final service = ExtractionService();
  service.loadCookies();
  ref.onDispose(() => service.dispose());
  return service;
});

final playlistServiceProvider = Provider<PlaylistService>((ref) {
  final extraction = ref.watch(extractionServiceProvider);
  final service = PlaylistService(extraction);
  ref.onDispose(() => service.dispose());
  return service;
});

final extractionStateProvider = StateNotifierProvider<ExtractionStateNotifier, AsyncValue<MediaInfo?>>((ref) {
  final service = ref.watch(extractionServiceProvider);
  return ExtractionStateNotifier(service);
});

class ExtractionStateNotifier extends StateNotifier<AsyncValue<MediaInfo?>> {
  final ExtractionService _service;

  ExtractionStateNotifier(this._service) : super(const AsyncData(null));

  Future<MediaInfo> extract(String url) async {
    state = const AsyncLoading();
    try {
      final info = await _service.extract(url);
      state = AsyncData(info);
      return info;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }
}

final cookieProvider = StateProvider<String>((ref) {
  return '';
});

final playlistStateProvider = StateNotifierProvider<PlaylistStateNotifier, AsyncValue<List<MediaInfo>>>((ref) {
  final service = ref.watch(playlistServiceProvider);
  return PlaylistStateNotifier(service);
});

class PlaylistStateNotifier extends StateNotifier<AsyncValue<List<MediaInfo>>> {
  final PlaylistService _service;

  PlaylistStateNotifier(this._service) : super(const AsyncData([]));

  Future<List<MediaInfo>> getPlaylistVideos(String url) async {
    state = const AsyncLoading();
    try {
      final videos = await _service.getPlaylistVideos(url);
      state = AsyncData(videos);
      return videos;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }
}
