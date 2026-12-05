import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import 'add_game_sheet.dart';
import 'add_score_sheet.dart';
import 'card_logo_sheet.dart';
import 'game_detail_screen.dart';
import 'journal_icon.dart';
import 'settings_screen.dart';
import 'widgets.dart';

/// One system's games, opened by tapping its card on the home carousel.
/// Long-press a game for Add new score / Configure / Delete.
class SystemGamesScreen extends StatefulWidget {
  const SystemGamesScreen({
    super.key,
    required this.store,
    required this.system,
  });

  final AppStore store;
  final RetroSystem system;

  @override
  State<SystemGamesScreen> createState() => _SystemGamesScreenState();
}

class _SystemGamesScreenState extends State<SystemGamesScreen> {
  List<Game> _games = [];
  Map<int, int?> _bestScores = {};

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
    final games = (await widget.store.repo.getGames())
        .where((g) => g.systemId == widget.system.id)
        .toList();
    final best = <int, int?>{};
    for (final g in games) {
      best[g.id] = await widget.store.repo.bestScore(g.id);
    }
    if (mounted) {
      setState(() {
        _games = games;
        _bestScores = best;
      });
    }
  }

  Future<void> _openAddGame() async {
    await openAddGame(context, widget.store, systemId: widget.system.id);
    await _load();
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
              leading: Icon(
                Icons.delete,
                color: Theme.of(ctx).colorScheme.error,
              ),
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${game.name} deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final system = widget.system;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(system.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.style),
            tooltip: 'Card logo',
            onPressed: () => editCardLogo(context, widget.store, system),
          ),
          SettingsScreen.cog(context, widget.store),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: accentBar(system.accentColors, height: 6),
        ),
      ),
      body: _games.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No games for this system yet. Tap + to add one.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : GridView.builder(
              padding: EdgeInsets.fromLTRB(
                12,
                12,
                12,
                backToJournalPadding(context),
              ),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemCount: _games.length,
              itemBuilder: (context, i) {
                final game = _games[i];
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
                        style: text.titleSmall,
                      ),
                      Text(
                        best == null
                            ? 'No scores yet'
                            : 'Best ${NumberFormat('#,##0').format(best)}',
                        maxLines: 1,
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(
        action: FloatingActionButton(
          tooltip: 'Add game',
          onPressed: _openAddGame,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}

enum _GameAction { addScore, configure, delete }
