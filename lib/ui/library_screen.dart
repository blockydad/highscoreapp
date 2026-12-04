import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'add_game_sheet.dart';
import 'logo.dart';
import 'settings_screen.dart';
import 'system_carousel.dart';
import 'system_games_screen.dart';

/// Home screen: a cover-flow carousel of the systems you've logged games
/// for, on burl woodgrain. Tap a system to see its games.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<SystemSummary> _systems = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.store.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final repo = widget.store.repo;
    final systems = await repo.getSystems();
    final bundled = await BundledAssets.load();
    String? ifBundled(String? path) =>
        path != null && bundled.contains(path) ? path : null;
    final games = await repo.getGames();
    final counts = <int, int>{};
    final best = <int, int>{};
    for (final g in games) {
      counts[g.systemId] = (counts[g.systemId] ?? 0) + 1;
      final b = await repo.bestScore(g.id);
      if (b != null && b > (best[g.systemId] ?? -1)) best[g.systemId] = b;
    }
    if (mounted) {
      setState(() {
        _loaded = true;
        _systems = [
          for (final s in systems)
            if (counts.containsKey(s.id))
              SystemSummary(
                system: s,
                gameCount: counts[s.id]!,
                bestScore: best[s.id],
                photoAsset: ifBundled(s.imageAsset),
                logoAsset: ifBundled(BundledAssets.logoFor(s.imageAsset)),
              ),
        ];
      });
    }
  }

  Future<void> _openAddGame() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddGameSheet(store: widget.store),
    );
    await _load();
  }

  Future<void> _openSystem(SystemSummary s) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SystemGamesScreen(store: widget.store, system: s.system),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        toolbarHeight: 64,
        title: const SizedBox(height: 44, child: GameJournalLogo()),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(store: widget.store),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage('assets/images/burl.jpg'),
            fit: BoxFit.cover,
          ),
          const ColoredBox(color: Color(0x33000000)),
          if (_loaded && _systems.isEmpty)
            Center(
              child: Container(
                margin: const EdgeInsets.all(32),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'No games yet. Tap + to add your first retro game.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            )
          else if (_systems.isNotEmpty)
            SystemCarousel(systems: _systems, onOpen: _openSystem),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add game',
        onPressed: _openAddGame,
        backgroundColor: Colors.black,
        foregroundColor: const Color(0xFF7FE3FF),
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFF7FE3FF), width: 2),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
