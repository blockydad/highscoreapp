import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../store.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  final AppStore store;

  Future<void> _exportBackup(BuildContext context) async {
    try {
      final data = await store.repo.exportBackup();
      final dir = await getTemporaryDirectory();
      final file = File(
        p.join(dir.path, 'highscore-backup-${DateTime.now().millisecondsSinceEpoch}.json'),
      );
      await file.writeAsString(jsonEncode(data));
      await Share.shareXFiles([XFile(file.path)], text: 'Highscore backup');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result == null || result.files.single.path == null) return;
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import backup?'),
        content: const Text(
          'This replaces all current games and scores with the backup contents.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final file = File(result.files.single.path!);
      final data = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      await store.repo.importBackup(data);
      await store.reload();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup imported.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _buy(BuildContext context) async {
    final ok = await store.entitlements.purchasePremium();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Premium activated.'
                : store.entitlements.lastError ?? 'Purchase did not complete.',
          ),
        ),
      );
    }
  }

  Future<void> _restore(BuildContext context) async {
    final ok = await store.entitlements.restorePurchases();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Purchases restored.'
                : store.entitlements.lastError ?? 'No purchases to restore.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.palette),
              title: const Text('Theme'),
              trailing: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                  ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                ],
                selected: {store.themeMode},
                onSelectionChanged: (s) => store.setThemeMode(s.first),
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.star),
              title: const Text('Premium'),
              subtitle: Text(
                store.isPremium
                    ? 'Active — screenshots and box art fetch enabled.'
                    : 'Inactive — screenshots and box art fetch are locked.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: store.isPremium ? null : () => _buy(context),
                      child: const Text('Subscribe \$1.99/yr'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _restore(context),
                      child: const Text('Restore'),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Export backup'),
              subtitle: const Text('Save all data as a JSON file.'),
              onTap: () => _exportBackup(context),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Import backup'),
              subtitle: const Text('Replace all data from a JSON file.'),
              onTap: () => _importBackup(context),
            ),
            const Divider(),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('About'),
              subtitle: Text('Highscore — retro gaming high score tracker. Data is stored locally on this device.'),
            ),
          ],
        ),
      ),
    );
  }
}
