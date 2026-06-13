import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/logger.dart';
import '../models/download_task.dart';

class HistoryEntry {
  final String id;
  final String title;
  final String url;
  final String savePath;
  final int sizeBytes;
  final DateTime completedAt;

  const HistoryEntry({
    required this.id,
    required this.title,
    required this.url,
    required this.savePath,
    required this.sizeBytes,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'url': url,
    'savePath': savePath,
    'sizeBytes': sizeBytes,
    'completedAt': completedAt.toIso8601String(),
  };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
    id: json['id'] as String,
    title: json['title'] as String,
    url: json['url'] as String,
    savePath: json['savePath'] as String,
    sizeBytes: json['sizeBytes'] as int? ?? 0,
    completedAt: DateTime.parse(json['completedAt'] as String),
  );

  String get sizeFormatted {
    final s = sizeBytes;
    if (s < 1024) return '$s B';
    if (s < 1024 * 1024) return '${(s / 1024).toStringAsFixed(1)} KB';
    return '${(s / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class DownloadHistoryService {
  static final DownloadHistoryService _instance = DownloadHistoryService._();
  factory DownloadHistoryService() => _instance;
  DownloadHistoryService._();

  List<HistoryEntry> _history = [];
  List<HistoryEntry> get history => List.unmodifiable(_history);

  Future<String> get _filePath async {
    final dir = await getApplicationDocumentsDirectory();
    return '${dir.path}/download_history.json';
  }

  Future<void> load() async {
    try {
      final path = await _filePath;
      final file = File(path);
      if (!await file.exists()) return;
      final contents = await file.readAsString();
      final list = jsonDecode(contents) as List<dynamic>;
      _history = list.map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)).toList();
      _history.sort((a, b) => b.completedAt.compareTo(a.completedAt));
      Logger.i('DownloadHistoryService', 'Loaded ${_history.length} history entries');
    } catch (e, st) {
      Logger.e('DownloadHistoryService', 'Failed to load history', e, st);
      _history = [];
    }
  }

  Future<void> add(DownloadTask task) async {
    _history.insert(0, HistoryEntry(
      id: task.id,
      title: task.title,
      url: task.url,
      savePath: task.savePath,
      sizeBytes: task.receivedBytes,
      completedAt: DateTime.now(),
    ));
    await _save();
  }

  Future<void> remove(String id) async {
    _history.removeWhere((e) => e.id == id);
    await _save();
  }

  Future<void> clear() async {
    _history.clear();
    await _save();
  }

  Future<void> _save() async {
    try {
      final path = await _filePath;
      final file = File(path);
      await file.writeAsString(jsonEncode(_history.map((e) => e.toJson()).toList()));
    } catch (e, st) {
      Logger.e('DownloadHistoryService', 'Failed to save history', e, st);
    }
  }
}
