import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/media_info.dart';
import '../providers/download_provider.dart';
import '../l10n/strings.dart';
import '../widgets/quality_selector.dart';
import 'download_screen.dart';

class MediaInfoScreen extends ConsumerStatefulWidget {
  final MediaInfo mediaInfo;

  const MediaInfoScreen({super.key, required this.mediaInfo});

  @override
  ConsumerState<MediaInfoScreen> createState() => _MediaInfoScreenState();
}

class _MediaInfoScreenState extends ConsumerState<MediaInfoScreen> {
  StreamOption? _selectedOption;
  int _formatIndex = 0;
  bool _downloadThumbnail = false;

  @override
  void initState() {
    super.initState();
    _selectDefaultOption();
  }

  void _selectDefaultOption() {
    final info = widget.mediaInfo;
    if (info.muxedStreams.isNotEmpty) {
      _selectedOption = info.muxedStreams.first;
    } else if (info.audioStreams.isNotEmpty) {
      _selectedOption = info.audioStreams.first;
    } else if (info.videoStreams.isNotEmpty) {
      _selectedOption = info.videoStreams.first;
    }
  }

  List<StreamOption> get _mp4Streams {
    final info = widget.mediaInfo;
    if (info.source == MediaSource.youtube) {
      final muxedMp4 = info.muxedStreams.where((s) => s.container == 'mp4').toList();
      final videoMp4 = info.videoStreams.where((s) => s.container == 'mp4').toList();
      final all = [...muxedMp4, ...videoMp4];
      if (all.isNotEmpty) return all;
    }
    final all = [...info.muxedStreams, ...info.videoStreams];
    if (all.isNotEmpty) return all;
    return info.audioStreams;
  }

  List<StreamOption> get _mp3Streams {
    final info = widget.mediaInfo;
    if (info.audioStreams.isNotEmpty) return info.audioStreams;
    if (info.source == MediaSource.youtube) {
      return info.muxedStreams;
    }
    return info.muxedStreams;
  }

  void _onFormatChanged(int index) {
    setState(() {
      _formatIndex = index;
      final streams = index == 0 ? _mp4Streams : _mp3Streams;
      _selectedOption = streams.isNotEmpty ? streams.first : null;
    });
  }

  void _onOptionSelected(StreamOption opt) {
    setState(() => _selectedOption = opt);
  }

  void _startDownload() {
    final option = _selectedOption;
    if (option == null) return;

    final tasks = ref.read(downloadTasksProvider.notifier);
    final downloadService = ref.read(downloadServiceProvider);

    tasks.startDownload(widget.mediaInfo, option, convertToMp3: _formatIndex == 1);

    if (_downloadThumbnail && widget.mediaInfo.thumbnailUrl != null) {
      downloadService.getSaveDir().then((saveDir) {
        downloadService.downloadThumbnail(
          widget.mediaInfo.thumbnailUrl!,
          saveDir,
          widget.mediaInfo.title,
        );
      });
    }

    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DownloadScreen()),
    );
  }

  String _formatDuration(Duration? d) {
    if (d == null) return '';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h}h ${m}m ${s}s';
    return '${m}m ${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.mediaInfo;
    final theme = Theme.of(context);
    final strs = AppStrings.of(context);

    final streams = _formatIndex == 0 ? _mp4Streams : _mp3Streams;
    final category = _formatIndex == 0 ? strs.formatMp4 : strs.formatMp3;

    return Scaffold(
      appBar: AppBar(title: Text(strs.mediaInfo)),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info.thumbnailUrl != null)
              Image.network(
                info.thumbnailUrl!,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
                loadingBuilder: (_, child, progress) {
                  if (progress == null) return child;
                  return Container(
                    height: 200,
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  );
                },
                errorBuilder: (_, _, _) => Container(
                  height: 200,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: const Icon(Icons.broken_image, size: 48),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(info.title, style: theme.textTheme.titleMedium),
                  if (info.author != null) ...[
                    const SizedBox(height: 4),
                    Text(info.author!, style: theme.textTheme.bodySmall),
                  ],
                  if (info.duration != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.timer, size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 4),
                        Text(_formatDuration(info.duration), style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Chip(
                    label: Text(info.source == MediaSource.youtube ? 'YouTube' : 'Other'),
                    avatar: Icon(
                      info.source == MediaSource.youtube ? Icons.video_library : Icons.web,
                      size: 16,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strs.selectFormat, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('MP4'), icon: Icon(Icons.videocam, size: 18)),
                      ButtonSegment(value: 1, label: Text('MP3'), icon: Icon(Icons.audiotrack, size: 18)),
                    ],
                    selected: {_formatIndex},
                    onSelectionChanged: (v) => _onFormatChanged(v.first),
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(height: 12),
                  QualitySelector(
                    category: category,
                    options: streams,
                    selected: _selectedOption,
                    onSelect: _onOptionSelected,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: CheckboxListTile(
                dense: true,
                value: _downloadThumbnail,
                onChanged: (v) => setState(() => _downloadThumbnail = v ?? false),
                title: const Text('Download thumbnail'),
                subtitle: const Text('Save cover image as .jpg'),
                secondary: const Icon(Icons.image, size: 20),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: _selectedOption != null ? _startDownload : null,
                  icon: const Icon(Icons.download),
                  label: Text(strs.download),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
