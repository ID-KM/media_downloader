import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/extraction_provider.dart';

class UrlInputField extends ConsumerStatefulWidget {
  final void Function(String url) onSubmit;

  const UrlInputField({super.key, required this.onSubmit});

  @override
  ConsumerState<UrlInputField> createState() => _UrlInputFieldState();
}

class _UrlInputFieldState extends ConsumerState<UrlInputField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  bool _isBatch = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _focusNode.unfocus();
    widget.onSubmit(text);
  }

  @override
  Widget build(BuildContext context) {
    final extractionState = ref.watch(extractionStateProvider);
    final isLoading = extractionState.isLoading;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            focusNode: _focusNode,
            maxLines: _isBatch ? 5 : 1,
            decoration: InputDecoration(
              hintText: _isBatch
                  ? 'Paste multiple URLs, one per line...'
                  : 'Paste video/playlist URL here...',
              prefixIcon: const Icon(Icons.link),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(_isBatch ? Icons.link : Icons.dynamic_feed,
                        size: 20),
                    tooltip: _isBatch ? 'Single URL' : 'Batch mode',
                    onPressed: () => setState(() => _isBatch = !_isBatch),
                  ),
                  if (_controller.text.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () {
                        _controller.clear();
                        setState(() {});
                      },
                    ),
                ],
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              filled: true,
            ),
            textInputAction: _isBatch ? TextInputAction.newline : TextInputAction.go,
            onSubmitted: _isBatch ? null : (_) => _submit(),
            onChanged: (_) => setState(() {}),
          ),
          if (_isBatch)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 14, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text('One URL per line',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          )),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: isLoading ? null : _submit,
              icon: isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download),
              label: Text(isLoading ? 'Extracting...' : 'Download'),
            ),
          ),
        ],
      ),
    );
  }
}
