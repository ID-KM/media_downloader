class AppConstants {
  static const String appName = 'Media Downloader';
  static const String defaultSaveDir = '/Download';
  static const List<String> supportedDomains = [
    'youtube.com',
    'youtu.be',
    'm.youtube.com',
    'www.youtube.com',
  ];

  static const Duration httpTimeout = Duration(seconds: 30);
  static const int maxConcurrentDownloads = 3;

  static const Map<String, String> defaultHeaders = {
    'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
  };
}
