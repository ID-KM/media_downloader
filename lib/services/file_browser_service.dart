import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../core/logger.dart';

class DownloadedFile {
  final String name;
  final String path;
  final int sizeBytes;
  final DateTime modified;
  final String extension;

  DownloadedFile({
    required this.name,
    required this.path,
    required this.sizeBytes,
    required this.modified,
    required this.extension,
  });

  String get sizeFormatted {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1024 * 1024) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class FileBrowserService {
  static final FileBrowserService _instance = FileBrowserService._();
  factory FileBrowserService() => _instance;
  FileBrowserService._();

  Future<String> getDownloadPath() async {
    if (Platform.isAndroid) {
      try {
        final dir = Directory('/storage/emulated/0/Download/MediaDownloader');
        if (!await dir.exists()) await dir.create(recursive: true);
        final test = File('${dir.path}/.test');
        await test.writeAsString('');
        await test.delete();
        return dir.path;
      } catch (_) {
        Logger.w('FileBrowserService', 'Direct path blocked, using external storage dir');
      }
      final ext = await getExternalStorageDirectory();
      if (ext != null) {
        final dir = Directory('${ext.path}/MediaDownloader');
        if (!await dir.exists()) await dir.create(recursive: true);
        return dir.path;
      }
    }
    final appDir = await getApplicationDocumentsDirectory();
    return '${appDir.path}/MediaDownloader';
  }

  Future<List<DownloadedFile>> listDownloads() async {
    final path = await getDownloadPath();
    final dir = Directory(path);

    if (!await dir.exists()) {
      await dir.create(recursive: true);
      return [];
    }

    final files = <DownloadedFile>[];
    try {
      await for (final entity in dir.list()) {
        if (entity is File) {
          final stat = await entity.stat();
          final ext = entity.path.split('.').last.toLowerCase();
          files.add(DownloadedFile(
            name: entity.uri.pathSegments.last,
            path: entity.path,
            sizeBytes: stat.size,
            modified: stat.modified,
            extension: ext,
          ));
        }
      }
    } catch (e, st) {
      Logger.e('FileBrowserService', 'Failed to list downloads', e, st);
    }

    files.sort((a, b) => b.modified.compareTo(a.modified));
    return files;
  }

  Future<bool> deleteFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        Logger.i('FileBrowserService', 'Deleted: $path');
        return true;
      }
      return false;
    } catch (e, st) {
      Logger.e('FileBrowserService', 'Failed to delete: $path', e, st);
      return false;
    }
  }

  Future<int> getTotalSize() async {
    final files = await listDownloads();
    return files.fold<int>(0, (sum, f) => sum + f.sizeBytes);
  }

  Future<int> getFileCount() async {
    final files = await listDownloads();
    return files.length;
  }
}
