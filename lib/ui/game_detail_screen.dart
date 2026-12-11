import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/media_paths.dart';
import '../services/twin_galaxies/tg_models.dart';
import '../store.dart';
import 'add_score_sheet.dart';
import 'journal_icon.dart';
import 'rooms/share_to_rooms_sheet.dart';
import 'rooms/couch_plus_icon.dart';
import 'score_history.dart';
import 'share_card.dart';
import 'settings_screen.dart';
import 'twin_galaxies/tg_widgets.dart';
import 'widgets.dart';

class GameDetailScreen extends StatefulWidget {
  const GameDetailScreen({
    super.key,
    required this.store,
    required this.gameId,
  });

  final AppStore store;
  final int gameId;

  @override
  State<GameDetailScreen> createState() => _GameDetailScreenState();
}

class _GameDetailScreenState extends State<GameDetailScreen> {
  Game? _game;
  RetroSystem? _system;
  List<ScoreEntry> _scores = [];
  TgLink? _tgLink;
  bool _tgCollapsed = false;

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
    final tgLink = await widget.store.repo.getTgLink(game.id);
    var tgCollapsed = false;
    if (tgLink != null) {
      try {
        tgCollapsed = await widget.store.prefs.getBool(
          TgGameSection.collapsedKey(game.id),
        );
      } catch (_) {
        // No saved preference: show the card open.
      }
    }
    if (mounted) {
      setState(() {
        _tgLink = tgLink;
        _tgCollapsed = tgCollapsed;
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

  /// Long-press a score to fix a typo, the date, mode or difficulty.
  void _editScore(ScoreEntry s) {
    if (_game == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          AddScoreSheet(store: widget.store, game: _game!, score: s),
    ).then((_) => _load());
  }

  Future<bool> _confirmDelete(ScoreEntry s) async {
    final score = NumberFormat('#,##0').format(s.score);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this score?'),
        content: Text('$score (achieved ${s.achievedOn}) will be removed.'),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _viewScreenshot(File shot) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: GestureDetector(
          onTap: () => Navigator.of(ctx).pop(),
          child: InteractiveViewer(child: Image.file(shot)),
        ),
      ),
    );
  }

  Future<void> _deleteScore(ScoreEntry s) async {
    await widget.store.repo.deleteScore(s.id);
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Score deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final game = _game;
    final system = _system;
    if (game == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(game.name),
        actions: [SettingsScreen.cog(context, widget.store)],
      ),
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
                  alignment: Alignment.topCenter,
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
                            Flexible(
                              child: Text(
                                system.name,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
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
          TgGameSection(
            store: widget.store,
            game: game,
            system: system,
            link: _tgLink,
            onChanged: _load,
            collapsed: _tgCollapsed,
            onCollapsedChanged: (v) {
              setState(() => _tgCollapsed = v);
              widget.store.prefs.setBool(
                TgGameSection.collapsedKey(game.id),
                v,
              );
            },
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.only(bottom: backToJournalPadding(context)),
              itemCount: _scores.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    children: [
                      ScoreHistoryPanel(store: widget.store, scores: _scores),
                      if (_scores.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('No high scores yet.'),
                        ),
                    ],
                  );
                }
                final s = _scores[index - 1];
                final best = _scores.first.score;
                final subtitle = [
                  if (s.modeLabel != null) 'Mode: ${s.modeLabel}',
                  if (s.difficultyLabel != null)
                    'Difficulty: ${s.difficultyLabel}',
                  if (s.playedOnLabel != null) 'Where: ${s.playedOnLabel}',
                  if (s.controller != null) 'Controller: ${s.controller}',
                  'Achieved ${s.achievedOn}',
                ].join(' · ');
                final shot = MediaPaths.existingFile(s.screenshotPath);
                return Dismissible(
                  key: ValueKey(s.id),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: Colors.red,
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: const Icon(Icons.delete, color: Colors.white),
                  ),
                  confirmDismiss: (_) => _confirmDelete(s),
                  onDismissed: (_) => _deleteScore(s),
                  child: ListTile(
                    onLongPress: () => _editScore(s),
                    leading: shot != null
                        ? GestureDetector(
                            onTap: () => _viewScreenshot(shot),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                shot,
                                width: 48,
                                height: 48,
                                cacheWidth: decodePx(context, 48),
                                fit: BoxFit.cover,
                              ),
                            ),
                          )
                        : const Icon(Icons.emoji_events),
                    title: Text(
                      NumberFormat('#,##0').format(s.score),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(subtitle),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(
                            widget.store.isPremium ? Icons.ios_share : Icons.lock,
                          ),
                          tooltip: 'Share card',
                          onPressed: () => openShareCard(
                            context,
                            widget.store,
                            game: game,
                            system: system,
                            score: s,
                            isPersonalBest: s.score == best,
                            journalNotice: _tgLink != null,
                          ),
                        ),
                        if (widget.store.rooms.visible && system != null)
                          IconButton(
                            key: ValueKey('share-to-rooms-${s.id}'),
                            icon: const CouchPlusIcon(),
                            tooltip: 'Share to Game Rooms',
                            onPressed: () => openShareToRooms(
                              context,
                              widget.store,
                              game: game,
                              system: system,
                              score: s,
                            ),
                          ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Delete score',
                          onPressed: () async {
                            if (await _confirmDelete(s)) {
                              await _deleteScore(s);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(
        action: FloatingActionButton.extended(
          onPressed: _openAddScore,
          icon: const Icon(Icons.add),
          label: const Text('Add high score'),
        ),
      ),
    );
  }
}
