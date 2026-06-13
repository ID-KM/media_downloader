import 'package:flutter/material.dart';

class AppStrings {
  static AppStrings of(BuildContext context) => AppStrings();

  String get appName => 'Media Downloader';
  String get pasteUrlHint => 'Paste video/playlist URL here...';
  String get download => 'Download';
  String get extracting => 'Extracting...';
  String get mediaInfo => 'Media Info';
  String get downloads => 'Downloads';
  String get noActiveDownloads => 'No active downloads';
  String get selectFormat => 'Select Format';
  String get audioOnly => 'Audio Only';
  String get videoOnly => 'Video Only';
  String get muxed => 'Muxed (Video+Audio)';
  String get failed => 'Failed';
  String get retry => 'Retry';
  String get cancel => 'Cancel';
  String get completed => 'Completed';
  String get waiting => 'Waiting...';
  String get cancelled => 'Cancelled';
  String get unknownSize => 'Unknown size';
  String get noVideosFound => 'No videos found in playlist';
  String get pasteUrl => 'Paste a video or playlist URL';
  String get permissionDenied => 'Storage permission denied. Please grant in Settings.';

  String get formatMp4 => 'MP4 Video';
  String get formatMp3 => 'MP3 Audio';
  String get downloadThumbnail => 'Download thumbnail';

  static bool isRtl(BuildContext context) {
    return Directionality.of(context) == TextDirection.rtl;
  }
}
