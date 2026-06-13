import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/logger.dart';
import '../providers/extraction_provider.dart';
import '../providers/download_provider.dart';
import '../l10n/strings.dart';
import '../widgets/url_input_field.dart';
import 'media_info_screen.dart';
import 'download_screen.dart';
import 'files_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  @override
  Widget build(BuildContext context) {
    final strs = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(strs.appName),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.folder),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FilesScreen())),
            tooltip: 'Downloads',
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
            tooltip: 'Settings',
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 40),
              Icon(Icons.ondemand_video, size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 8),
              Text(strs.pasteUrl, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 24),
              UrlInputField(onSubmit: _onSubmit),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  void _onSubmit(String text) async {
    final urls = text
        .split(RegExp(r'[\n\r]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty && Uri.tryParse(s)?.hasAuthority == true);

    if (urls.length > 1) {
      _handleBatch(urls.toList());
    } else {
      _handleSingle(urls.isNotEmpty ? urls.first : text);
    }
  }

  void _handleSingle(String url) async {
    final extraction = ref.read(extractionStateProvider.notifier);

    try {
      final info = await extraction.extract(url);
      if (!mounted) return;

      if (info.isPlaylist) {
        _handlePlaylist(url);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => MediaInfoScreen(mediaInfo: info),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppStrings.of(context).failed}: ${e.toString()}'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _handleBatch(List<String> urls) async {
    final extraction = ref.read(extractionServiceProvider);
    final tasks = ref.read(downloadTasksProvider.notifier);
    int done = 0;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Processing 0 / ${urls.length}...'),
        duration: const Duration(days: 1),
        backgroundColor: Colors.blue.shade700,
      ),
    );

    for (final url in urls) {
      try {
        final info = await extraction.extract(url);
        if (!info.isPlaylist) {
          final muxed = [...info.muxedStreams, ...info.videoStreams];
          if (muxed.isNotEmpty) {
            tasks.startDownload(info, muxed.first);
          } else if (info.audioStreams.isNotEmpty) {
            tasks.startDownload(info, info.audioStreams.first);
          }
        }
      } catch (e) {
        Logger.e('HomeScreen', 'Batch failed for $url', e);
      }
      done++;
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Processing $done / ${urls.length}...'),
            duration: Duration(seconds: done == urls.length ? 2 : 10),
            backgroundColor: Colors.blue.shade700,
          ),
        );
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Done: $done / ${urls.length} processed'),
        backgroundColor: Colors.green.shade700,
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DownloadScreen()),
    );
  }

  void _handlePlaylist(String url) async {
    final playlist = ref.read(playlistStateProvider.notifier);

    try {
      final videos = await playlist.getPlaylistVideos(url);
      if (!mounted) return;

      if (videos.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).noVideosFound)),
        );
        return;
      }

      final tasks = ref.read(downloadTasksProvider.notifier);
      tasks.startPlaylistDownloads(videos);

      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const DownloadScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppStrings.of(context).failed}: ${e.toString()}'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }
}
