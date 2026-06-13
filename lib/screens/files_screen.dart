import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import '../services/file_browser_service.dart';
import 'media_player_screen.dart';

final fileBrowserProvider = Provider<FileBrowserService>((ref) => FileBrowserService());
final downloadedFilesProvider = FutureProvider.autoDispose<List<DownloadedFile>>((ref) {
  return ref.watch(fileBrowserProvider).listDownloads();
});

class FilesScreen extends ConsumerWidget {
  const FilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filesAsync = ref.watch(downloadedFilesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Downloads'),
        actions: [
          filesAsync.when(
            loading: () => const SizedBox(),
            error: (_, _) => const SizedBox(),
            data: (files) => files.isNotEmpty
                ? Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Center(
                      child: Text(
                        '${files.length} files',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  )
                : const SizedBox(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(downloadedFilesProvider),
          ),
        ],
      ),
      body: filesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (files) {
          if (files.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.folder_open, size: 64, color: theme.colorScheme.onSurfaceVariant),
                  const SizedBox(height: 16),
                  Text('No downloaded files yet',
                      style: theme.textTheme.bodyLarge),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(downloadedFilesProvider),
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: files.length,
              itemBuilder: (_, i) {
                final file = files[i];
                return _FileTile(file: file, theme: theme, ref: ref);
              },
            ),
          );
        },
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  final DownloadedFile file;
  final ThemeData theme;
  final WidgetRef ref;

  const _FileTile({required this.file, required this.theme, required this.ref});

  IconData _iconForExt(String ext) {
    switch (ext) {
      case 'mp4':
      case 'mkv':
      case 'webm':
      case 'avi':
        return Icons.video_file;
      case 'mp3':
      case 'aac':
      case 'wav':
      case 'flac':
      case 'ogg':
      case 'm4a':
        return Icons.audio_file;
      default:
        return Icons.insert_drive_file;
    }
  }

  Color _colorForExt(String ext) {
    switch (ext) {
      case 'mp4':
      case 'mkv':
      case 'webm':
        return Colors.blue;
      case 'mp3':
      case 'aac':
      case 'flac':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: _colorForExt(file.extension).withAlpha(30),
          child: Icon(_iconForExt(file.extension),
              color: _colorForExt(file.extension)),
        ),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${file.sizeFormatted}  •  ${_formatDate(file.modified)}',
          style: theme.textTheme.bodySmall,
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) => _handleAction(v, context),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'play', child: Text('Play')),
            const PopupMenuItem(value: 'open', child: Text('Open externally')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
            const PopupMenuItem(value: 'share', child: Text('Share')),
          ],
        ),
        onTap: () => _playFile(context),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  bool get _isMedia {
    return ['mp4', 'mkv', 'webm', 'avi', 'mov', 'mp3', 'aac', 'wav', 'flac', 'ogg', 'm4a']
        .contains(file.extension);
  }

  Future<void> _playFile(BuildContext context) async {
    if (!_isMedia) {
      await _openFileExternally(context);
      return;
    }
    if (!File(file.path).existsSync()) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File no longer exists')),
        );
      }
      return;
    }
    if (context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MediaPlayerScreen(filePath: file.path, title: file.name),
        ),
      );
    }
  }

  Future<void> _openFileExternally(BuildContext context) async {
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Cannot open: ${result.message}')),
        );
      }
    }
  }

  Future<void> _handleAction(String action, BuildContext context) async {
    switch (action) {
      case 'play':
        await _playFile(context);
      case 'open':
        await _openFileExternally(context);
      case 'delete':
        final confirm = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Delete file?'),
            content: Text('Delete "${file.name}"?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
        if (confirm == true) {
          await FileBrowserService().deleteFile(file.path);
          ref.invalidate(downloadedFilesProvider);
        }
      case 'share':
        // Will implement with share_plus if needed
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Share not yet supported')),
        );
    }
  }
}
