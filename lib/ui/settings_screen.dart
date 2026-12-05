import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/backup_service.dart';
import '../store.dart';
import 'credits_screen.dart';
import 'journal_icon.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.store});

  /// The settings cog for app bars on every screen but Settings itself.
  static Widget cog(BuildContext context, AppStore store) => IconButton(
        icon: const Icon(Icons.settings),
        tooltip: 'Settings',
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => SettingsScreen(store: store)),
        ),
      );

  final AppStore store;

  Future<void> _exportBackup(BuildContext context) async {
    try {
      final bytes = await BackupService(store.repo).buildZip();
      final stamp = DateFormat('yyyy-MM-dd-HHmm').format(DateTime.now());
      // Opens the system "save" screen (Downloads by default on Android) with
      // the file name filled in; the backup is written wherever it's saved.
      final saved = await FilePicker.platform.saveFile(
        dialogTitle: 'Save backup',
        fileName: 'game-journal-backup-$stamp.zip',
        type: FileType.custom,
        allowedExtensions: ['zip'],
        bytes: bytes,
      );
      if (saved != null && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Backup saved.')));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip', 'json'],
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
      final images = await BackupService(
        store.repo,
      ).importFrom(result.files.single.path!);
      await store.reload();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              images == 0
                  ? 'Backup imported.'
                  : 'Backup imported with $images images.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Import failed: $e')));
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
          padding: const EdgeInsets.only(bottom: backToJournalClearance),
          children: [
            ListTile(
              leading: const Icon(Icons.palette),
              title: const Text('Theme'),
              // Below the title rather than trailing it, so the wider
              // Righteous labels never squeeze the title.
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('Auto')),
                    ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                  ],
                  selected: {store.themeMode},
                  onSelectionChanged: (s) => store.setThemeMode(s.first),
                ),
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
              subtitle: const Text(
                'Save all games, scores and images as a .zip file on this device.',
              ),
              onTap: () => _exportBackup(context),
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Import backup'),
              subtitle: const Text(
                'Replace all games and scores from a backup file.',
              ),
              onTap: () => _importBackup(context),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.favorite_outline),
              title: const Text('Credits'),
              subtitle: const Text('Photo credits, fonts and trademarks.'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CreditsScreen()),
              ),
            ),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('About'),
              subtitle: Text(
                'Game Journal — a private high score journal for classic games. Data is stored locally on this device.',
              ),
            ),
          ],
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(),
    );
  }
}
