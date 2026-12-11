import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/backup_service.dart';
import '../services/entitlement_service.dart';
import '../services/logo_pack_service.dart';
import '../services/plan_limits.dart';
import '../store.dart';
import 'credits_screen.dart';
import 'journal_icon.dart';
import 'premium.dart';
import 'rooms/rooms_settings.dart';
import 'request_system_sheet.dart';
import 'twin_galaxies/tg_evidence_screen.dart';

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
    // A logo pack picked here only adds card logos; games and scores are
    // left alone. (Logo packs have no menu item of their own yet.)
    final path = result.files.single.path!;
    final bytes = await File(path).readAsBytes();
    if (LogoPackService.isLogoPack(bytes)) {
      try {
        final n = await LogoPackService(store.repo).importBytes(bytes);
        await store.reload();
        if (context.mounted) {
          _snack(context, 'Card logos set for $n system${n == 1 ? '' : 's'}.');
        }
      } catch (e) {
        if (context.mounted) _snack(context, 'Logo import failed: ${_plain(e)}');
      }
      return;
    }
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

  void _snack(BuildContext context, String text) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  static String _plain(Object e) => e
      .toString()
      .replaceFirst('FormatException: ', '')
      .replaceFirst('Bad state: ', '');

  Future<void> _toggleCloud(BuildContext context, bool on) async {
    if (on) {
      if (!await requirePremium(context, store, PremiumFeature.cloudBackup)) {
        return;
      }
      final ok = await store.cloud.enable();
      if (context.mounted) {
        _snack(
          context,
          ok
              ? 'Backed up to Google Drive. It will update automatically.'
              : 'Google Drive backup is off: ${store.cloud.lastError ?? 'sign-in was not completed.'}',
        );
      }
    } else {
      await store.cloud.disable();
    }
  }

  Future<void> _cloudBackupNow(BuildContext context) async {
    final ok = await store.cloud.backupNow();
    if (context.mounted) {
      _snack(
        context,
        ok ? 'Backed up to Google Drive.' : 'Backup failed: ${store.cloud.lastError}',
      );
    }
  }

  Future<void> _cloudRestore(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore from Google Drive?'),
        content: const Text(
          'This replaces all games, scores and images on this phone with your '
          'Google Drive backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final images = await store.cloud.restore();
      await store.reload();
      if (context.mounted) {
        _snack(
          context,
          images == null
              ? 'There is no backup in your Google Drive yet.'
              : 'Restored from Google Drive with $images images.',
        );
      }
    } catch (e) {
      if (context.mounted) _snack(context, 'Restore failed: ${_plain(e)}');
    }
  }

  Future<void> _betaTool(
    BuildContext context,
    Future<void> Function(BetaTestStore s) change,
    String done,
  ) async {
    await store.entitlements.applyTestChange(change);
    if (context.mounted) _snack(context, done);
  }

  Widget _premiumSection(BuildContext context) {
    final e = store.entitlements;
    final sub = e.subscription;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(
            sub.isPremium ? Icons.verified : Icons.star_outline,
            color: sub.isPremium ? neonBlueDark(context) : null,
          ),
          title: Row(
            children: [
              Text(premiumStatusTitle(sub)),
              if (e.isTestStore) ...[
                const SizedBox(width: 8),
                const _BetaChip(),
              ],
            ],
          ),
          subtitle: sub.isPremium
              ? Text(premiumStatusDetail(sub))
              : FutureBuilder<int>(
                  future: store.repo.gameCount(),
                  builder: (context, snap) => Text(
                    '${snap.data ?? 0} of ${FreePlan.maxGames} games on 1 system. '
                    'Premium unlocks every system, unlimited games and more.',
                  ),
                ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PaywallScreen(store: store),
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
        ),
        if (e.isTestStore)
          ExpansionTile(
            leading: const Icon(Icons.science_outlined),
            title: const Text('Beta test store tools'),
            subtitle: const Text('Simulate the subscription. Nobody is charged.'),
            children: [
              ListTile(
                dense: true,
                leading: const Icon(Icons.fast_forward),
                title: Text(
                  sub.status == PlanStatus.trial
                      ? 'End the free trial now'
                      : 'Jump to the renewal date',
                ),
                subtitle: const Text(
                  'Renews if auto-renew is on, otherwise Premium ends.',
                ),
                enabled: sub.isPremium,
                onTap: () => _betaTool(
                  context,
                  (s) => s.skipToEndOfPeriod(),
                  'Jumped ahead to the end of the period.',
                ),
              ),
              SwitchListTile(
                dense: true,
                secondary: const Icon(Icons.autorenew),
                title: const Text('Auto-renew'),
                subtitle: const Text('Off is the same as cancelling.'),
                value: sub.isPremium && sub.willRenew,
                onChanged: sub.isPremium
                    ? (on) => _betaTool(
                          context,
                          (s) => s.setAutoRenew(on),
                          on ? 'Auto-renew is on.' : 'Subscription cancelled; Premium stays until the end date.',
                        )
                    : null,
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.restart_alt),
                title: const Text('Reset to a brand-new user'),
                subtitle: const Text('Back to free, with the trial available again.'),
                onTap: () => _betaTool(
                  context,
                  (s) => s.reset(),
                  'Reset to the free plan.',
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _cloudSection(BuildContext context) {
    final c = store.cloud;
    final premium = store.isPremium;
    final last = c.lastBackupAt;
    final status = c.busy
        ? 'Backing up…'
        : c.lastError != null && c.enabled
            ? 'Last attempt failed: ${c.lastError}'
            : last != null
                ? 'Last backup ${DateFormat.yMMMd().add_jm().format(last)}.'
                : 'Backs up to your own Google Drive whenever your journal changes.';
    return Column(
      children: [
        SwitchListTile(
          secondary: Icon(premium ? Icons.cloud_sync : Icons.lock),
          title: const Row(
            children: [
              Flexible(child: Text('Google Drive backup')),
              SizedBox(width: 8),
              PremiumTag(small: true),
            ],
          ),
          subtitle: Text(status),
          value: premium && c.enabled,
          onChanged: c.busy ? null : (on) => _toggleCloud(context, on),
        ),
        if (premium && c.enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: c.busy ? null : () => _cloudBackupNow(context),
                    icon: const Icon(Icons.backup),
                    label: const Text('Back up now'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: c.busy ? null : () => _cloudRestore(context),
                    icon: const Icon(Icons.cloud_download),
                    label: const Text('Restore'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _deleteEvidenceAnswers(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all planner answers?'),
        content: const Text(
          'Your Twin Galaxies evidence planning answers are deleted from '
          'this phone for every game. Linked tracks and scores stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final n = await store.repo.clearAllEvidenceAnswers();
    await resetEvidenceIntros(store);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            n == 0
                ? 'There were no saved answers.'
                : 'Deleted answers for $n game${n == 1 ? '' : 's'}.',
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
          padding: EdgeInsets.only(bottom: backToJournalPadding(context)),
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
            _premiumSection(context),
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
            _cloudSection(context),
            const Divider(),
            GameRoomsSettings(store: store),
            ListTile(
              key: const ValueKey('tg-delete-all-answers'),
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Delete evidence planner answers'),
              subtitle: const Text(
                'Twin Galaxies evidence planning answers are saved on this '
                'phone by Attract Mode. Delete them for every game.',
              ),
              onTap: () => _deleteEvidenceAnswers(context),
            ),
            ListTile(
              leading: Icon(store.isPremium ? Icons.add_box : Icons.lock),
              title: const Row(
                children: [
                  Flexible(child: Text('Request a new system')),
                  SizedBox(width: 8),
                  PremiumTag(small: true),
                ],
              ),
              subtitle: const Text(
                "Missing a system you play? Ask for it and we'll look at adding it.",
              ),
              onTap: () => openRequestSystem(context, store),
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
                'Attract Mode, a personal high score journal for classic systems. Your data is stored on this phone (and in your own Google Drive if you turn on backup).',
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

Color neonBlueDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? neonBlue
        : const Color(0xFF0088AA);

class _BetaChip extends StatelessWidget {
  const _BetaChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        'BETA',
        style: TextStyle(
          fontSize: 10,
          color: Theme.of(context).colorScheme.onTertiaryContainer,
        ),
      ),
    );
  }
}
