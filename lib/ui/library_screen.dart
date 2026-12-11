import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../services/home_widgets.dart';
import '../services/media_paths.dart';
import '../store.dart';
import 'add_game_sheet.dart';
import 'card_logo_sheet.dart';
import 'logo.dart';
import 'rooms/rooms_screen.dart';
import 'settings_screen.dart';
import 'system_carousel.dart';
import 'system_games_screen.dart';
import 'wide_system_carousel.dart';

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

  /// Wide cards in a vertical carousel instead of tall cards side by side.
  bool _wide = false;
  static const _layoutKey = 'home_layout';

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_load);
    _load();
    // Quick Log widgets open straight to the Add game sheet.
    HomeWidgets.addGameRequests.addListener(_openAddGameFromWidget);
    HomeWidgets.takeLaunchedForAddGame().then((yes) {
      if (yes) _openAddGameFromWidget();
    });
    widget.store.prefs
        .getString(_layoutKey)
        .then((v) {
          if (mounted && v == 'wide') setState(() => _wide = true);
        })
        .catchError((_) {});
  }

  void _toggleLayout() {
    setState(() => _wide = !_wide);
    widget.store.prefs
        .setString(_layoutKey, _wide ? 'wide' : 'tall')
        .catchError((_) {});
  }

  @override
  void dispose() {
    widget.store.removeListener(_load);
    HomeWidgets.addGameRequests.removeListener(_openAddGameFromWidget);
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
    for (final g in games) {
      counts[g.systemId] = (counts[g.systemId] ?? 0) + 1;
    }
    if (mounted) {
      final summaries = [
        for (final s in systems)
          if (counts.containsKey(s.id))
            SystemSummary(
              system: s,
              gameCount: counts[s.id]!,
              photoAsset: ifBundled(s.imageAsset),
              logoFile: MediaPaths.existingFile(s.customLogoPath),
            ),
      ];
      precacheSystemPhotos(context, summaries);
      setState(() {
        _loaded = true;
        _systems = summaries;
      });
    }
  }

  void _openAddGameFromWidget() {
    if (mounted) _openAddGame();
  }

  Future<void> _openAddGame() async {
    await openAddGame(context, widget.store);
    await _load();
  }

  /// Long press a system card: change or remove its logo (Premium).
  Future<void> _editLogo(SystemSummary s) async {
    await editCardLogo(context, widget.store, s.system);
    await _load();
  }

  Future<void> _openSystem(SystemSummary s) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SystemGamesScreen(store: widget.store, system: s.system),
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
        title: const SizedBox(height: 44, child: AttractModeLogo()),
        actions: [
          // Rebuilds when Game Rooms turns on or off (for example the
          // preview switch in Settings), so the couch appears right away.
          ListenableBuilder(
            listenable: widget.store.rooms,
            builder: (context, _) => widget.store.rooms.visible
                ? GameRoomsButton(store: widget.store)
                : const SizedBox.shrink(),
          ),
          // The gear opens a small menu: Settings, and Flip layout (tall
          // side-by-side cards or stacked wide cards).
          PopupMenuButton<String>(
            key: const Key('home-gear-menu'),
            icon: const Icon(Icons.settings),
            tooltip: 'Settings and layout',
            onSelected: (v) {
              if (v == 'settings') {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SettingsScreen(store: widget.store),
                  ),
                );
              } else if (v == 'layout') {
                _toggleLayout();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  leading: Icon(Icons.settings),
                  title: Text('Settings'),
                ),
              ),
              PopupMenuItem(
                key: const Key('home-layout-toggle'),
                value: 'layout',
                enabled: _systems.isNotEmpty,
                child: ListTile(
                  leading: Icon(_wide ? Icons.view_carousel : Icons.view_agenda),
                  title: const Text('Flip layout'),
                ),
              ),
            ],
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
            const EmptyJournalHint()
          else if (_systems.isNotEmpty && _wide)
            // The heading sits where it does over the side-by-side cards,
            // and the first wide card starts where those cards do.
            LayoutBuilder(
              builder: (context, constraints) => Padding(
                padding: EdgeInsets.only(
                  top: SystemCarousel.cardTopFor(constraints.maxHeight),
                ),
                child: VerticalSystemCarousel(
                  systems: _systems,
                  onOpen: _openSystem,
                  onLongPress: _editLogo,
                ),
              ),
            )
          else if (_systems.isNotEmpty)
            SystemCarousel(
              systems: _systems,
              onOpen: _openSystem,
              onLongPress: _editLogo,
            ),
          if (_loaded)
            LayoutBuilder(
              builder: (context, constraints) {
                final h = constraints.maxHeight;
                // Centred between the title bar and the top of the cards
                // (or of the empty-journal message).
                final space = _systems.isEmpty
                    ? EmptyJournalHint.messageTopFor(h)
                    : SystemCarousel.cardTopFor(h);
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: space,
                    child: const Center(child: GameJournalHeading()),
                  ),
                );
              },
            ),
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

/// "Game Journal" between two glowing electric-blue rules: the heading over
/// the home carousel, so "Back to Journal" always has a place to return to.
class GameJournalHeading extends StatelessWidget {
  const GameJournalHeading({super.key});

  static const Color _blue = Color(0xFF7FE3FF);

  @override
  Widget build(BuildContext context) {
    Widget rule() => Expanded(
      child: Container(
        height: 2,
        decoration: BoxDecoration(
          color: _blue,
          boxShadow: [
            BoxShadow(color: _blue.withValues(alpha: 0.6), blurRadius: 6),
          ],
        ),
      ),
    );
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              rule(),
              // Shrinks rather than overflows on very narrow screens, always
              // leaving some rule either side.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(0, constraints.maxWidth - 48),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      'Game Journal',
                      style: TextStyle(
                        fontFamily: 'Righteous',
                        fontSize: 26,
                        height: 1.0,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              rule(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fresh-install home: a message on the wood with a glowing arrow curving
/// down to the add button in the lower right.
class EmptyJournalHint extends StatelessWidget {
  const EmptyJournalHint({super.key});

  /// Top of the message box on a home screen body [height] tall.
  static double messageTopFor(double height) => height * 0.26;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final messageTop = messageTopFor(size.height);
        return Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _HintArrowPainter(
                  // From under the message's right side...
                  start: Offset(size.width * 0.62, messageTop + 150),
                  // ...to just above and left of the add button.
                  end: Offset(size.width - 62, size.height - 96),
                ),
              ),
            ),
            Positioned(
              top: messageTop,
              left: 32,
              right: 32,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF5F0DC)),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "You haven't added any games yet!",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Righteous',
                        fontSize: 22,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Tap + to add your first one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Righteous',
                        fontSize: 15,
                        color: Color(0xFF7FE3FF),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HintArrowPainter extends CustomPainter {
  _HintArrowPainter({required this.start, required this.end});

  final Offset start;
  final Offset end;

  static const Color _blue = Color(0xFF7FE3FF);

  @override
  void paint(Canvas canvas, Size size) {
    final control = Offset(start.dx - 10, end.dy - 40);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
    // Arrowhead along the curve's final direction.
    final dir = end - control;
    final unit = dir / dir.distance;
    final normal = Offset(-unit.dy, unit.dx);
    const head = 16.0;
    final tip = Path()
      ..moveTo(
        end.dx - unit.dx * head + normal.dx * head * 0.6,
        end.dy - unit.dy * head + normal.dy * head * 0.6,
      )
      ..lineTo(end.dx, end.dy)
      ..lineTo(
        end.dx - unit.dx * head - normal.dx * head * 0.6,
        end.dy - unit.dy * head - normal.dy * head * 0.6,
      );
    for (final (blur, opacity) in [(8.0, 0.6), (0.0, 1.0)]) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _blue.withValues(alpha: opacity)
        ..maskFilter = blur > 0
            ? MaskFilter.blur(BlurStyle.normal, blur)
            : null;
      canvas.drawPath(path, paint);
      canvas.drawPath(tip, paint);
    }
  }

  @override
  bool shouldRepaint(_HintArrowPainter old) =>
      old.start != start || old.end != end;
}
