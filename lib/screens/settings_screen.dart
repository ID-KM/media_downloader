import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/extraction_provider.dart';
import '../services/file_browser_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _fileCount = 0;
  String _totalSize = '';
  late TextEditingController _cookieController;

  @override
  void initState() {
    super.initState();
    _cookieController = TextEditingController();
    _loadStats();
    _initCookieField();
  }

  @override
  void dispose() {
    _cookieController.dispose();
    super.dispose();
  }

  Future<void> _initCookieField() async {
    final prefs = await SharedPreferences.getInstance();
    final cookies = prefs.getString('youtube_cookies') ?? '';
    _cookieController.text = cookies;
  }

  Future<void> _saveCookies() async {
    final cookies = _cookieController.text;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('youtube_cookies', cookies);
    ref.read(extractionServiceProvider).setCookies(cookies);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cookies saved')),
      );
    }
  }

  Future<void> _loadStats() async {
    final browser = FileBrowserService();
    final count = await browser.getFileCount();
    final total = await browser.getTotalSize();
    setState(() {
      _fileCount = count;
      _totalSize = total < 1024 * 1024
          ? '${(total / 1024).toStringAsFixed(1)} KB'
          : '${(total / (1024 * 1024)).toStringAsFixed(1)} MB';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const SizedBox(height: 8),
          _section('YouTube', [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _cookieController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'YouTube Cookies',
                  hintText: 'Paste cookies here to bypass rate limiting',
                  border: OutlineInputBorder(),
                  helperText: 'Get from browser DevTools (Application → Cookies → youtube.com)',
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: FilledButton.icon(
                onPressed: _saveCookies,
                icon: const Icon(Icons.save),
                label: const Text('Save Cookies'),
              ),
            ),
          ]),
          _section('Storage', [
            _tile(Icons.folder, 'Download location', '/Download/MediaDownloader'),
            _tile(Icons.insert_drive_file, 'Downloaded files', '$_fileCount files ($_totalSize)'),
          ]),
          _section('Downloads', [
            SwitchListTile(
              title: const Text('Show notifications'),
              subtitle: const Text('Show progress in notification bar'),
              value: true,
              onChanged: (_) {},
              secondary: const Icon(Icons.notifications),
            ),
            SwitchListTile(
              title: const Text('Background downloads'),
              subtitle: const Text('Continue when app is closed'),
              value: true,
              onChanged: (_) {},
              secondary: const Icon(Icons.downloading),
            ),
          ]),
          _section('Appearance', [
            ListTile(
              leading: const Icon(Icons.palette),
              title: const Text('Theme'),
              subtitle: const Text('Follow system'),
              trailing: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode)),
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.settings)),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode)),
                ],
                selected: const {ThemeMode.system},
                onSelectionChanged: (_) {},
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ]),
          _section('About', [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Version'),
              subtitle: const Text('1.0.0'),
            ),
            ListTile(
              leading: const Icon(Icons.code),
              title: const Text('Built with'),
              subtitle: const Text('Flutter 3.41.6 • Dart 3.11.4'),
            ),
          ]),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                  )),
        ),
        ...children,
        const Divider(),
      ],
    );
  }

  ListTile _tile(IconData icon, String title, String subtitle) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
    );
  }
}
