import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/media_info.dart';

class QualitySelector extends StatelessWidget {
  final List<StreamOption> options;
  final String category;
  final StreamOption? selected;
  final ValueChanged<StreamOption> onSelect;

  const QualitySelector({
    super.key,
    required this.options,
    required this.category,
    required this.selected,
    required this.onSelect,
  });

  String _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return 'Unknown size';
    final formatter = NumberFormat.compact();
    return formatter.format(bytes);
  }

  IconData _icon() {
    switch (category) {
      case 'Audio Only':
        return Icons.music_note;
      case 'Video Only':
        return Icons.videocam;
      default:
        return Icons.video_library;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(
            children: [
              Icon(_icon(), size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 6),
              Text(category, style: theme.textTheme.titleSmall),
            ],
          ),
        ),
        RadioGroup<StreamOption>(
          groupValue: selected,
          onChanged: (v) {
            if (v != null) onSelect(v);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: options.map((opt) => Card(
              margin: const EdgeInsets.only(bottom: 4),
              child: ListTile(
                dense: true,
                leading: Radio<StreamOption>(value: opt),
                title: Text(opt.label, style: const TextStyle(fontSize: 14)),
                subtitle: Text(
                  _formatSize(opt.sizeBytes),
                  style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                ),
                trailing: opt.bitrate != null
                    ? Text(
                        '${opt.bitrate! ~/ 1000}kbps',
                        style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
                      )
                    : null,
                onTap: () => onSelect(opt),
              ),
            )).toList(),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
