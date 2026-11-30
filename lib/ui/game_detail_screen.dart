import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../store.dart';
import 'add_score_sheet.dart';
import 'widgets.dart';

class GameDetailScreen extends StatefulWidget {
  const GameDetailScreen({super.key, required this.store, required this.gameId});

  final AppStore store;
  final int gameId;

  @override
  State<GameDetailScreen> createState() => _GameDetailScreenState();
}

class _GameDetailScreenState extends State<GameDetailScreen> {
  Game? _game;
  RetroSystem? _system;
  List<ScoreEntry> _scores = [];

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
    final game = await widget.store.repo.getGame(widget.gameId);
    if (game == null) return;
    final system = await widget.store.repo.getSystem(game.systemId);
    final scores = await widget.store.repo.getScores(game.id);
    if (mounted) {
      setState(() {
        _game = game;
        _system = system;
        _scores = scores;
      });
    }
  }

  void _openAddScore() {
    if (_game == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AddScoreSheet(store: widget.store, game: _game!),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final system = _system;
    if (game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: Text(game.name)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                boxArtImage(
                  game.boxArtPath,
                  width: 96,
                  height: 132,
                  accent: system?.accentColors,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        game.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      if (system != null) ...[
                        const SizedBox(height: 4),
                        accentBar(system.accentColors),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            systemImage(
                              system.imageAsset,
                              size: 20,
                              accent: system.accentColors,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              system.name,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        '${_scores.length} high score${_scores.length == 1 ? '' : 's'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _scores.isEmpty
                ? const Center(child: Text('No high scores yet.'))
                : ListView.builder(
                    itemCount: _scores.length,
                    itemBuilder: (context, index) {
                      final s = _scores[index];
                      final subtitle = [
                        if (s.modeLabel != null) 'Mode: ${s.modeLabel}',
                        if (s.difficultyLabel != null)
                          'Difficulty: ${s.difficultyLabel}',
                        'Achieved ${s.achievedOn}',
                      ].join(' · ');
                      return Dismissible(
                        key: ValueKey(s.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) async {
                          await widget.store.repo.deleteScore(s.id);
                          await _load();
                        },
                        child: ListTile(
                          leading: s.screenshotPath != null &&
                                  File(s.screenshotPath!).existsSync()
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(s.screenshotPath!),
                                    width: 48,
                                    height: 48,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : const Icon(Icons.emoji_events),
                          title: Text(
                            NumberFormat('#,##0').format(s.score),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          subtitle: Text(subtitle),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddScore,
        icon: const Icon(Icons.add),
        label: const Text('Add high score'),
      ),
    );
  }
}
