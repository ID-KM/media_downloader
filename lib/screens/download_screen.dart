import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/download_task.dart';
import '../providers/download_provider.dart';
import '../l10n/strings.dart';
import '../widgets/progress_card.dart';

class DownloadScreen extends ConsumerWidget {
  const DownloadScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(downloadTasksProvider);
    final strs = AppStrings.of(context);
    final active = tasks.where((t) => t.status == DownloadStatus.downloading || t.status == DownloadStatus.converting).length;
    final completed = tasks.where((t) => t.status == DownloadStatus.completed).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(strs.downloads),
        actions: [
          if (completed > 0)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Clear completed',
              onPressed: () {
                final history = ref.read(downloadHistoryProvider);
                history.clear();
                ref.read(downloadTasksProvider.notifier).refreshHistory();
              },
            ),
          if (tasks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(
                child: Text(
                  '$completed/${tasks.length}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
        ],
      ),
      body: tasks.isEmpty
          ? Center(child: Text(strs.noActiveDownloads))
          : Column(
              children: [
                if (active > 0)
                  LinearProgressIndicator(
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  ),
                Expanded(
                  child: ReorderableListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: tasks.length,
                    onReorder: (old, new_) =>
                        ref.read(downloadTasksProvider.notifier).reorderTasks(old, new_),
                    proxyDecorator: (child, _, _) => Material(
                      elevation: 4,
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: child,
                    ),
                    itemBuilder: (_, i) {
                      final task = tasks[i];
                      return ProgressCard(
                        key: ValueKey(task.id),
                        task: task,
                        onCancel: task.status == DownloadStatus.downloading
                            ? () => ref.read(downloadTasksProvider.notifier).cancelTask(task.id)
                            : null,
                        onRetry: task.status == DownloadStatus.failed
                            ? () => ref.read(downloadTasksProvider.notifier).retryTask(task.id)
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
