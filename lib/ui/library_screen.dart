import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import 'add_game_sheet.dart';
import 'add_score_sheet.dart';
import 'game_detail_screen.dart';
import 'logo.dart';
import 'settings_screen.dart';
import 'widgets.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  List<RetroSystem> _systems = [];
  Map<int, List<Game>> _gamesBySystem = {};
  Map<int, int> _bestScores = {};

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
    final systems = await widget.store.repo.getSystems();
    final games = await widget.store.repo.getGames();
    final bySystem = <int, List<Game>>{};
    for (final g in games) {
      (bySystem[g.systemId] ??= []).add(g);
    }
    final best = <int, int>{};
    for (final g in games) {
      best[g.id] = await widget.store.repo.bestScore(g.id) ?? 0;
    }
    if (mounted) {
      setState(() {
        _systems = systems.where((s) => bySystem.containsKey(s.id)).toList();
        _gamesBySystem = bySystem;
        _bestScores = best;
      });
    }
  }

  void _openAddGame() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddGameSheet(store: widget.store),
    ).then((_) => _load());
  }

  Future<void> _showGameMenu(Game game) async {
    final action = await showModalBottomSheet<_GameAction>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                game.name,
                style: Theme.of(ctx).textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events),
              title: const Text('Add new score'),
              onTap: () => Navigator.of(ctx).pop(_GameAction.addScore),
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Configure'),
              onTap: () => Navigator.of(ctx).pop(_GameAction.configure),
            ),
            ListTile(
              leading: Icon(Icons.delete, color: Theme.of(ctx).colorScheme.error),
              title: Text(
                'Delete',
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
              onTap: () => Navigator.of(ctx).pop(_GameAction.delete),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _GameAction.addScore:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => AddScoreSheet(store: widget.store, game: game),
        );
      case _GameAction.configure:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => AddGameSheet(store: widget.store, game: game),
        );
      case _GameAction.delete:
        await _confirmDeleteGame(game);
    }
    await _load();
  }

  Future<void> _confirmDeleteGame(Game game) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${game.name}?'),
        content: const Text(
          'You are about to delete this game entirely. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.store.repo.deleteGame(game.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${game.name} deleted.')),
      );
    }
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
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SettingsScreen(store: widget.store),
              ),
            ),
          ),
        ],
      ),
      body: _systems.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No games yet. Tap + to add your first retro game.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              itemCount: _systems.length,
              itemBuilder: (context, index) {
                final system = _systems[index];
                final games = _gamesBySystem[system.id] ?? [];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Row(
                        children: [
                          systemImage(
                            system.imageAsset,
                            size: 36,
                            accent: system.accentColors,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              system.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Text(
                            '${games.length} game${games.length == 1 ? '' : 's'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    accentBar(system.accentColors),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(12),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.72,
                      ),
                      itemCount: games.length,
                      itemBuilder: (context, i) {
                        final game = games[i];
                        final best = _bestScores[game.id];
                        return GestureDetector(
                          onLongPress: () => _showGameMenu(game),
                          onTap: () => Navigator.of(context)
                              .push(
                                MaterialPageRoute<void>(
                                  builder: (_) => GameDetailScreen(
                                    store: widget.store,
                                    gameId: game.id,
                                  ),
                                ),
                              )
                              .then((_) => _load()),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: boxArtImage(
                                  game.boxArtPath,
                                  width: double.infinity,
                                  height: double.infinity,
                                  accent: system.accentColors,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                game.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              Text(
                                best == null
                                    ? 'No scores yet'
                                    : 'Best ${NumberFormat('#,##0').format(best)}',
                                maxLines: 1,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddGame,
        child: const Icon(Icons.add),
      ),
    );
  }
}

enum _GameAction { addScore, configure, delete }
