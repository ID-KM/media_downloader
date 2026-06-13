# Media Downloader — PROJECT_MAP

## [TECH_STACK]

| Layer | Technology | Version | Purpose |
|-------|-----------|---------|---------|
| Framework | Flutter | 3.41.6 (stable) | Cross-platform UI (Android/iOS) |
| Language | Dart | 3.11.4 | App logic |
| State Mgmt | flutter_riverpod | 2.6.1 | Global download queue + extraction state |
| Extraction | youtube_explode_dart | 3.0.5 | YouTube metadata & streams (no API key) |
| HTTP/Download | dio | 5.9.2 | Thumbnail download only (primary DL → flutter_downloader) |
| HTML Parse | html | 0.15.5 | Custom site extraction |
| HTTP Client | http | 1.3.0 | HTML scraping for extractors |
| Background DL | flutter_downloader | 1.12.0 | Primary download engine (WorkManager + NSURLSession, system notifications) |
| File Open | open_filex | 4.7.0 | Open downloaded files from app |
| Video Player | video_player | 2.9.5 | Built-in media player |
| MP3 Transcoding | ffmpeg_kit_flutter_min_gpl | 6.0.3 | Real MP3 conversion via libmp3lame |
| Permissions | permission_handler | 11.4.0 | Storage + notification permissions |
| File Paths | path_provider | ^2.1.5 | Local storage directories |
| Logging | core/logger.dart | custom | 4-level async logger (debugPrint) |
| i18n | l10n/strings.dart | custom | RTL-ready string constants |

## [SYSTEM_FLOW]

```
User Input (URL) ─── Single or Batch (multi-line)
     │
     ▼
┌──────────────────────────────┐
│ extraction_service           │  Dispatches by domain:
│  youtube  → youtube_explode  │    youtube_explode_dart
│  vimeo    → VimeoExtractor   │    JSON config parsing
│  dm       → Dailymotion      │    Metadata API / oEmbed
│  instagram→ InstagramExtr.   │    OpenGraph + JSON-LD
│  tiktok   → TiktokExtractor  │    oEmbed + meta tags
│  facebook → FacebookExtr.    │    OpenGraph + JSON-LD +
│  other    → generic          │    HTML5 <video>/<audio> tags
└──────────┬───────────────────┘
           │ MediaInfo
           ▼
┌──────────────────────────────┐
│ media_info_screen            │  Metadata + quality grid
│ (Riverpod state)             │  Permissions checked before download
└──────────┬───────────────────┘
           │ Selected StreamOption
           ▼
┌──────────────────────────────┐
│ download_service             │  flutter_downloader.enqueue()
│ (Riverpod notifier)          │  System notification + background
│                              │  survival (survives app kill)
│  callback ←── ReceivePort ←──│  (background isolate → main isolate)
│  DownloadCallbackHandler     │
│                              │
│  On complete:                │
│   • MP3 transcoding (ffmpeg) │
│   • Save to history (JSON)   │
│                              │
│  Speed tracked via callback  │
│  progress deltas             │
│  • Cancel / Retry / Reorder  │
└──────────┬───────────────────┘
           │ File saved locally
           ▼
┌──────────────────────────────┐
│ files_screen                 │  Browse, Play (in-app player),
│ (ConsumerWidget)             │  Open externally, Delete, Share
│ (scans all save dirs)        │
└──────────────────────────────┘

      ═══ In-App Player ═══
      MediaPlayerScreen
      • Video: full controls (play/pause/seek)
      • Audio: info + open external
```

**Playlist Flow**: `playlist_service.dart` → `startPlaylistDownloads()` → Riverpod state update → `DownloadScreen` (ReorderableListView) rebuilds.

**Batch Flow**: `HomeScreen._onSubmit()` detects multi-line input → `_handleBatch()` → sequential `extraction.extract()` per URL → `downloadTasksNotifier.startDownload()` for each → auto-navigate to DownloadScreen.

## [ARCHITECTURE]

```
media_downloader/
├── lib/
│   ├── main.dart                        # ReceivePort + IsolateNameServer + callback
│   ├── app.dart                         # ProviderScope + MaterialApp + locale (ar/en)
│   ├── core/
│   │   ├── logger.dart
│   │   └── constants.dart
│   ├── models/
│   │   ├── media_info.dart
│   │   └── download_task.dart
│   ├── providers/
│   │   ├── download_provider.dart        # DownloadTasksNotifier (StateNotifier) + history merge
│   │   └── extraction_provider.dart      # ExtractionStateNotifier + PlaylistStateNotifier
│   ├── services/
│   │   ├── extraction_service.dart       # Dispatcher → 6 extractors + generic
│   │   ├── download_service.dart         # flutter_downloader.enqueue + ffmpeg MP3 + cancel/retry
│   │   ├── download_callback_handler.dart # Singleton bridge: background isolate → main isolate
│   │   ├── download_history_service.dart # JSON file persistence for completed downloads
│   │   ├── playlist_service.dart
│   │   ├── permission_service.dart       # Android 13+ storage + notification
│   │   ├── background_download_service.dart # Legacy flutter_downloader wrapper (standalone)
│   │   ├── file_browser_service.dart      # List/delete downloaded files (SAF fallback chain)
│   │   └── extractors/
│   │       ├── vimeo_extractor.dart
│   │       ├── dailymotion_extractor.dart
│   │       ├── instagram_extractor.dart   # OpenGraph + JSON-LD
│   │       ├── tiktok_extractor.dart      # oEmbed + meta tags
│   │       └── facebook_extractor.dart    # OpenGraph + JSON-LD
│   ├── screens/
│   │   ├── home_screen.dart               # ConsumerStatefulWidget, batch URL support
│   │   ├── media_info_screen.dart         # ConsumerStatefulWidget
│   │   ├── download_screen.dart           # ConsumerWidget, ReorderableListView + clear history
│   │   ├── files_screen.dart              # Browse + Play (in-app) + open + delete + share
│   │   ├── media_player_screen.dart       # VideoPlayerController + audio placeholder
│   │   └── settings_screen.dart           # Theme toggle + storage info + about
│   ├── widgets/
│   │   ├── url_input_field.dart           # Single/batch mode toggle
│   │   ├── quality_selector.dart
│   │   └── progress_card.dart             # Speed history summary
│   └── l10n/
│       └── strings.dart                   # AppStrings.of(context)
├── test/
│   ├── widget_test.dart                   # 12 tests
│   └── format_thumbnail_test.dart         # 4 tests
├── .github/workflows/
│   └── ci.yml                             # analyze + test + build_android
├── android/
├── ios/
├── pubspec.yaml
└── PROJECT_MAP.md
```

## [ORPHANS & PENDING]

### Fixed / Removed:

| Item | Resolution |
|------|-----------|
| `downloadStream()` in `extraction_service.dart` | Removed — all downloads (inc. YouTube) now use `dio.download()` with direct URLs from manifest |
| `customStream` param in download chain | Removed — unused after YouTube switched to dio |
| Progress callback spam causing UI lag | Fixed — throttled to 100ms intervals in `_notifyProgress()` |
| Batch URL import | Implemented — multi-line mode toggle in UrlInputField |
| Built-in media player | Implemented — MediaPlayerScreen with video_player package |
| Advanced playlist ordering | Implemented — ReorderableListView.builder in DownloadScreen |
| Download speed history / charts | Implemented — speed samples tracked, summary shown on completion |
| Android 14+ scoped storage | Fallback chain: write test → external storage → app documents — in all 3 services |
| Real MP3 transcoding (ffmpeg) | Added `ffmpeg_kit_flutter_min_gpl` — auto-converts audio when "MP3" selected |
| Instagram/TikTok/Facebook extractors | Created — follow Vimeo/Dailymotion pattern, use oEmbed + meta tags + JSON-LD |
| `ReceivePort` ↔ `IsolateNameServer` setup | Fixed — `main.dart` now creates `ReceivePort`, registers port, subscribes to callbacks |
| `DownloadTask` name conflict w/ flutter_downloader | Fixed — `hide DownloadTask` on package import |
| Download history persistence | Added `DownloadHistoryService` — saves/loads completed downloads to JSON |
| Background notifications + survival | `download_service.dart` now uses `flutter_downloader.enqueue()` instead of `dio.download()` |
| Clear completed history | Added — clear button in DownloadScreen app bar |

## [MILESTONE TRACKING]

| MS | Goal | Status | Verification |
|----|------|--------|-------------|
| M1 | Scaffold + extraction | COMPLETED | youtube_explode_dart + Vimeo + Dailymotion ✅ |
| M2 | URL input + media info | COMPLETED | Metadata, qualities, selection ✅ |
| M3 | Download engine | COMPLETED | flutter_downloader (background + notifications) + progress via callback ✅ |
| M4 | Playlist support | COMPLETED | Sequential download with state ✅ |
| M5 | Multi-site extraction | COMPLETED | 6 dedicated extractors + generic fallback ✅ |
| M6 | Polish + permissions | COMPLETED | Riverpod state, permission flow, i18n, RTL ✅ |
| M7 | Background + file browser | COMPLETED | flutter_downloader, speed display, file browser, settings, CI/CD ✅ |
| M8 | In-app media player | COMPLETED | video_player, play/pause/seek for video; audio info display ✅ |
| M9 | Batch URL import | COMPLETED | Multi-line toggle, sequential processing with progress ✅ |
| M10 | Download queue UX | COMPLETED | ReorderableListView + speed history tracking ✅ |
| M11 | SAF storage fallback | COMPLETED | Try-write → ext storage → doc dir in all 3 path methods ✅ |
| M12 | Real MP3 transcoding | COMPLETED | ffmpeg_kit auto-convert after download ✅ |
| M13 | Instagram/TikTok/Facebook | COMPLETED | oEmbed + OpenGraph + JSON-LD extractors ✅ |
| M14 | Download persistence + history | COMPLETED | DownloadHistoryService (JSON), merged with active tasks in UI ✅ |
| M15 | Background notifications | COMPLETED | flutter_downloader.enqueue() + ReceivePort + callback handling ✅ |
