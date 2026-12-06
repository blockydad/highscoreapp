import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../models.dart';
import '../services/libretro_boxart_service.dart';
import '../services/plan_limits.dart';
import '../store.dart';
import 'premium.dart';
import 'request_system_sheet.dart';
import 'widgets.dart';

/// Opens the add-game sheet, or the upgrade prompt first when the free plan
/// can't take another game ([systemId] is the system being added to, if
/// known).
Future<void> openAddGame(
  BuildContext context,
  AppStore store, {
  int? systemId,
}) async {
  if (!store.isPremium) {
    final perSystem = await store.repo.gamesPerSystem();
    final target = systemId ?? PlanLimits.homeSystem(perSystem);
    final block = target == null
        ? (perSystem.length > FreePlan.maxSystems
            ? LimitBlock.systemLimit
            : LimitBlock.none)
        : PlanLimits.checkAddGame(
            premium: false,
            gamesPerSystem: perSystem,
            systemId: target,
          );
    if (block != LimitBlock.none) {
      if (context.mounted) {
        await showUpgradePrompt(context, store, featureForBlock(block));
      }
      if (!store.isPremium) return;
    }
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => AddGameSheet(store: store, initialSystemId: systemId),
  );
}

class AddGameSheet extends StatefulWidget {
  const AddGameSheet({
    super.key,
    required this.store,
    this.game,
    this.initialSystemId,
  });

  final AppStore store;

  /// Preselects this system when adding (e.g. from a system's games screen).
  final int? initialSystemId;

  /// When set, the sheet edits this game ("Configure") instead of adding one.
  final Game? game;

  @override
  State<AddGameSheet> createState() => _AddGameSheetState();
}

class _AddGameSheetState extends State<AddGameSheet> {
  late final _nameController = TextEditingController(text: widget.game?.name);
  late String? _boxArtPath = widget.game?.boxArtPath;
  List<RetroSystem> _systems = [];
  RetroSystem? _system;
  bool _busy = false;
  Map<int, int> _perSystem = {};

  @override
  void initState() {
    super.initState();
    Future.wait([
      widget.store.repo.getSystems(),
      widget.store.repo.gamesPerSystem(),
    ]).then((r) {
      final systems = r[0] as List<RetroSystem>;
      if (mounted) {
        setState(() {
          _systems = systems;
          _perSystem = r[1] as Map<int, int>;
          final preset = widget.game?.systemId ??
              widget.initialSystemId ??
              (widget.store.isPremium
                  ? null
                  : PlanLimits.homeSystem(_perSystem));
          _system = preset != null
              ? systems.where((s) => s.id == preset).firstOrNull
              : null;
          _system ??= systems.isNotEmpty ? systems.first : null;
        });
      }
    });
  }

  /// Free plan: whether picking [s] here would go over the limits.
  LimitBlock _blockFor(RetroSystem s) {
    final editing = widget.game;
    return editing == null
        ? PlanLimits.checkAddGame(
            premium: widget.store.isPremium,
            gamesPerSystem: _perSystem,
            systemId: s.id,
          )
        : PlanLimits.checkMoveGame(
            premium: widget.store.isPremium,
            gamesPerSystem: _perSystem,
            fromSystemId: editing.systemId,
            toSystemId: s.id,
          );
  }

  Future<void> _onSystemChanged(RetroSystem? s) async {
    if (s == null) return;
    final block = _blockFor(s);
    if (block == LimitBlock.systemLimit) {
      await showUpgradePrompt(context, widget.store, PremiumFeature.systems);
      if (!mounted) return;
      if (!widget.store.isPremium) {
        setState(() {}); // Rebuild to snap the dropdown back.
        return;
      }
    }
    setState(() => _system = s);
  }

  Future<void> _fetchBoxArt() async {
    final name = _nameController.text.trim();
    final system = _system;
    if (name.isEmpty || system == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a game name first.')),
      );
      return;
    }
    if (!await requirePremium(context, widget.store, PremiumFeature.boxArt)) {
      return;
    }
    if (!mounted) return;
    final ss = widget.store.screenscraper;
    final useScreenScraper = ss.isConfigured;
    if (!useScreenScraper && !LibretroBoxArtService.supports(system.seedKey)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Box art lookup isn't available for ${system.name} yet. "
            'Add a picture from your photos instead.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final path = useScreenScraper
          ? await ss.fetchAndCacheBoxArt(
              systemId: system.screenscraperId,
              query: name,
            )
          : await widget.store.libretro.fetchAndCacheBoxArt(
              systemKey: system.seedKey!,
              query: name,
            );
      if (mounted) {
        setState(() => _boxArtPath = path);
        if (path == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No box art found for that name. Try the full title as it '
                'appears on the box.',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Box art fetch failed: ${e.toString().replaceFirst('Bad state: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 90);
    if (x == null) return;
    final path = await widget.store.storage.savePickedImage(x, subdir: 'boxart');
    if (mounted) setState(() => _boxArtPath = path);
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final system = _system;
    if (name.isEmpty || system == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a game name and pick a system.')),
      );
      return;
    }
    final block = _blockFor(system);
    if (block != LimitBlock.none) {
      await showUpgradePrompt(context, widget.store, featureForBlock(block));
      if (!mounted || !widget.store.isPremium) return;
    }
    setState(() => _busy = true);
    final editing = widget.game;
    if (editing == null) {
      await widget.store.repo.addGame(
        systemId: system.id,
        name: name,
        boxArtPath: _boxArtPath,
      );
    } else {
      await widget.store.repo.updateGame(
        id: editing.id,
        systemId: system.id,
        name: name,
        boxArtPath: _boxArtPath,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.game == null ? 'Add game' : 'Configure game',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Game name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<RetroSystem>(
              // Systems load asynchronously; re-create the field once they
              // arrive so it shows the right initial system.
              key: ValueKey('${_systems.length}-${_system?.id}'),
              initialValue: _system,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'System',
                border: OutlineInputBorder(),
              ),
              items: _systems
                  .map(
                    (s) => DropdownMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_blockFor(s) == LimitBlock.systemLimit)
                            const Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Icon(Icons.lock, size: 16),
                            ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _onSystemChanged,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => openRequestSystem(context, widget.store),
                child: const Text("Don't see your system?"),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                boxArtImage(
                  _boxArtPath,
                  width: 72,
                  height: 100,
                  accent: _system?.accentColors,
                  alignment: Alignment.topCenter,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _fetchBoxArt,
                        icon: Icon(
                          widget.store.isPremium
                              ? Icons.cloud_download
                              : Icons.lock,
                        ),
                        label: const Text('Fetch box art'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('From photos'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Take photo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(widget.game == null ? 'Save game' : 'Save changes'),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
