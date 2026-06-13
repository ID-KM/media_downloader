import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MediaPlayerScreen extends StatefulWidget {
  final String filePath;
  final String title;

  const MediaPlayerScreen({
    super.key,
    required this.filePath,
    required this.title,
  });

  @override
  State<MediaPlayerScreen> createState() => _MediaPlayerScreenState();
}

class _MediaPlayerScreenState extends State<MediaPlayerScreen> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isPlaying = false;
  bool _isVideo = false;

  @override
  void initState() {
    super.initState();
    final ext = widget.filePath.split('.').last.toLowerCase();
    _isVideo = ['mp4', 'mkv', 'webm', 'avi', 'mov'].contains(ext);
    if (_isVideo) {
      _initVideo();
    } else {
      setState(() => _isInitialized = true);
    }
  }

  void _initVideo() {
    _controller = VideoPlayerController.file(File(widget.filePath));
    _controller!.initialize().then((_) {
      if (mounted) {
        setState(() => _isInitialized = true);
        _controller!.play();
        _isPlaying = true;
      }
    }).catchError((e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load video: $e')),
        );
      }
    });
    _controller!.addListener(() {
      if (mounted) {
        setState(() {
          _isPlaying = _controller!.value.isPlaying;
        });
      }
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _formatDuration(Duration? d) {
    if (d == null) return '--:--';
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    if (h > 0) return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: _isVideo ? Colors.black : null,
      appBar: AppBar(
        title: Text(widget.title, style: const TextStyle(fontSize: 16)),
        backgroundColor: _isVideo ? Colors.black87 : null,
        foregroundColor: _isVideo ? Colors.white : null,
      ),
      body: Center(
        child: _isVideo ? _buildVideoPlayer(theme) : _buildAudioPlayer(theme),
      ),
    );
  }

  Widget _buildVideoPlayer(ThemeData theme) {
    if (!_isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    final controller = _controller!;
    final value = controller.value;
    final pos = value.position;
    final duration = value.duration;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () {
              setState(() {
                if (controller.value.isPlaying) {
                  controller.pause();
                } else {
                  controller.play();
                }
              });
            },
            child: Center(
              child: _isInitialized
                  ? AspectRatio(
                      aspectRatio: value.aspectRatio,
                      child: VideoPlayer(controller),
                    )
                  : const CircularProgressIndicator(color: Colors.white),
            ),
          ),
        ),
        Container(
          color: Colors.black87,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VideoProgressIndicator(controller, allowScrubbing: true, colors: VideoProgressColors(
                playedColor: theme.colorScheme.primary,
                bufferedColor: Colors.white24,
                backgroundColor: Colors.white10,
              )),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_formatDuration(pos), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  IconButton(
                    icon: Icon(
                      _isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                      color: Colors.white,
                      size: 40,
                    ),
                    onPressed: () {
                      if (_isPlaying) {
                        controller.pause();
                      } else {
                        controller.play();
                      }
                    },
                  ),
                  Text(_formatDuration(duration), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAudioPlayer(ThemeData theme) {
    final file = File(widget.filePath);
    final size = file.lengthSync();
    final sizeStr = size < 1024 * 1024
        ? '${(size / 1024).toStringAsFixed(1)} KB'
        : '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 160,
          height: 160,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(Icons.audiotrack, size: 64, color: theme.colorScheme.primary),
        ),
        const SizedBox(height: 24),
        Text(widget.title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(sizeStr, style: theme.textTheme.bodySmall),
        const SizedBox(height: 32),
        Icon(Icons.play_circle_filled, size: 64, color: theme.colorScheme.primary),
        const SizedBox(height: 8),
        Text('Open with external player',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
    );
  }
}
