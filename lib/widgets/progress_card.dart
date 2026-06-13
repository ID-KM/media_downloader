import 'package:flutter/material.dart';
import '../models/download_task.dart';
import '../l10n/strings.dart';

class ProgressCard extends StatelessWidget {
  final DownloadTask task;
  final VoidCallback? onCancel;
  final VoidCallback? onRetry;

  const ProgressCard({
    super.key,
    required this.task,
    this.onCancel,
    this.onRetry,
  });

  String _formatSpeed(int bytesPerSec) {
    if (bytesPerSec < 1024) return '$bytesPerSec B/s';
    if (bytesPerSec < 1024 * 1024) return '${(bytesPerSec / 1024).toStringAsFixed(1)} KB/s';
    return '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }

  String _statusText(BuildContext context) {
    final strs = AppStrings.of(context);
    switch (task.status) {
      case DownloadStatus.pending:
        return strs.waiting;
      case DownloadStatus.downloading:
        return '${(task.progress * 100).toStringAsFixed(1)}%';
      case DownloadStatus.converting:
        return 'Converting to MP3...';
      case DownloadStatus.completed:
        return strs.completed;
      case DownloadStatus.failed:
        return strs.failed;
      case DownloadStatus.cancelled:
        return strs.cancelled;
    }
  }

  Color _statusColor() {
    switch (task.status) {
      case DownloadStatus.pending:
        return Colors.grey;
      case DownloadStatus.downloading:
        return Colors.blue;
      case DownloadStatus.converting:
        return Colors.orange;
      case DownloadStatus.completed:
        return Colors.green;
      case DownloadStatus.failed:
        return Colors.red;
      case DownloadStatus.cancelled:
        return Colors.orange;
    }
  }

  IconData _statusIcon() {
    switch (task.status) {
      case DownloadStatus.pending:
        return Icons.hourglass_empty;
      case DownloadStatus.downloading:
        return Icons.downloading;
      case DownloadStatus.converting:
        return Icons.transform;
      case DownloadStatus.completed:
        return Icons.check_circle;
      case DownloadStatus.failed:
        return Icons.error;
      case DownloadStatus.cancelled:
        return Icons.cancel;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(_statusIcon(), size: 20, color: _statusColor()),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    task.title,
                    style: theme.textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onCancel != null && task.status == DownloadStatus.downloading)
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onCancel,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (task.status == DownloadStatus.downloading || task.status == DownloadStatus.converting)
              LinearProgressIndicator(
                value: task.status == DownloadStatus.converting ? null : task.progress,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _statusText(context),
                      style: TextStyle(fontSize: 12, color: _statusColor()),
                    ),
                    if (task.speedBytesPerSec != null && task.speedBytesPerSec! > 0) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.speed, size: 12, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 2),
                      Text(
                        task.speedFormatted,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (task.totalBytes != null && task.totalBytes! > 0)
                      Text(
                        '${(task.totalBytes! / (1024 * 1024)).toStringAsFixed(1)} MB',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (onRetry != null && task.status == DownloadStatus.failed) ...[
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh, size: 16),
                        label: Text(
                          AppStrings.of(context).retry,
                          style: const TextStyle(fontSize: 12),
                        ),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (task.status == DownloadStatus.completed && task.speedHistory.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${task.speedHistory.length} speed samples · avg ${_formatSpeed(task.speedHistory.reduce((a, b) => a + b) ~/ task.speedHistory.length)} · max ${_formatSpeed(task.speedHistory.reduce((a, b) => a > b ? a : b))}',
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            if (task.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  task.errorMessage!,
                  style: const TextStyle(fontSize: 12, color: Colors.red),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
