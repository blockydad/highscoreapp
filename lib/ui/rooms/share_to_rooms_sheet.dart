import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../models.dart';
import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../premium.dart';
import 'rooms_screen.dart';
import 'rooms_widgets.dart';

/// Shares one score to chosen rooms, each to the whole room or chosen
/// people. Only score fields and a public box-art file name are sent; the
/// score's own photo never leaves the phone.
Future<void> openShareToRooms(
  BuildContext context,
  AppStore store, {
  required Game game,
  required RetroSystem system,
  required ScoreEntry score,
}) async {
  if (!await requirePremium(context, store, PremiumFeature.gameRooms)) return;
  final backend = store.rooms.backend;
  if (backend == null || !context.mounted) return;
  if (backend.uid == null || backend.playerName == null) {
    // After a fresh start the saved sign-in and room name may not have
    // loaded yet: load them now (with a spinner) before falling back to the
    // lobby, which is only for people who really aren't set up.
    await _loadingWhile(context, backend.restore());
    if (!context.mounted) return;
  }
  if (backend.uid == null || backend.playerName == null) {
    // Sign-in and the room name live on the Game Rooms screen.
    await openGameRooms(context, store);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF141C22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => ShareToRoomsSheet(
      store: store,
      request: ShareRequest(
        gameKey: gameKeyFor(system.seedKey, system.name, game.name),
        gameTitle: game.name,
        systemName: system.name,
        systemKey: system.seedKey,
        score: score.score,
        achievedOn: score.achievedOn,
        mode: score.modeLabel,
        difficulty: score.difficultyLabel,
      ),
    ),
  );
}

Future<void> _loadingWhile(BuildContext context, Future<void> work) async {
  final nav = Navigator.of(context);
  var open = true;
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    ).whenComplete(() => open = false),
  );
  try {
    await work;
  } catch (_) {
    // Falls through to the checks after it.
  } finally {
    if (open) nav.pop();
  }
}

class ShareToRoomsSheet extends StatefulWidget {
  const ShareToRoomsSheet({
    super.key,
    required this.store,
    required this.request,
  });

  final AppStore store;
  final ShareRequest request;

  @override
  State<ShareToRoomsSheet> createState() => _ShareToRoomsSheetState();
}

class _Choice {
  bool on = false;
  bool wholeRoom = true;
  final Set<String> people = {};
}

class _ShareToRoomsSheetState extends State<ShareToRoomsSheet> {
  final Map<String, _Choice> _choices = {};
  bool _busy = false;

  RoomsBackend get _backend => widget.store.rooms.backend!;

  _Choice _choice(String id) => _choices.putIfAbsent(id, _Choice.new);

  int get _count => _choices.values.where((c) => c.on).length;

  Future<void> _share() async {
    setState(() => _busy = true);
    final r = widget.request;
    String? art;
    if (r.systemKey != null) {
      try {
        art = await widget.store.libretro.matchFile(
          systemKey: r.systemKey!,
          query: r.gameTitle,
        );
      } catch (_) {
        // Box art is optional; share without it.
      }
    }
    final request = ShareRequest(
      gameKey: art != null
          ? gameKeyForArt(r.systemKey, r.systemName, art)
          : r.gameKey,
      gameTitle: r.gameTitle,
      systemName: r.systemName,
      systemKey: r.systemKey,
      score: r.score,
      achievedOn: r.achievedOn,
      mode: r.mode,
      difficulty: r.difficulty,
      artFile: art,
    );
    try {
      for (final e in _choices.entries.where((e) => e.value.on)) {
        await _backend.shareScore(
          e.key,
          request,
          audience: e.value.wholeRoom ? null : e.value.people.toList(),
        );
      }
      if (mounted) {
        final n = _count;
        Navigator.of(context).pop();
        roomsSnack(context, 'Shared to $n room${n == 1 ? '' : 's'}.');
      }
    } on RoomsException catch (e) {
      if (mounted) roomsSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final sub = [
      if (r.mode != null) r.mode!,
      if (r.difficulty != null) r.difficulty!,
      r.achievedOn,
    ].join(' · ');
    final ready = _choices.values.any(
      (c) => c.on && (c.wholeRoom || c.people.isNotEmpty),
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => StreamBuilder<List<RoomSummary>>(
        stream: _backend.rooms(),
        builder: (context, snap) {
          final rooms = snap.data ?? const <RoomSummary>[];
          return ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            children: [
              const Text(
                'Share this score',
                style: TextStyle(
                  fontFamily: 'Righteous',
                  fontSize: 23,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    NumberFormat('#,##0').format(r.score),
                    style: const TextStyle(
                      fontFamily: 'EightBitAtari',
                      fontSize: 24,
                      color: neonBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      sub,
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const AtariLabel('Rooms'),
              if (snap.hasData && rooms.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    "You're not in any rooms yet.",
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              for (final room in rooms) ..._roomRows(room),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: const Color(0xFF2F3D46),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.lock_outline, color: Colors.white60, size: 18),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        "Your photos stay on this phone. Rooms only see the "
                        "score and the game's box art.",
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              NeonButton(
                key: const Key('share-to-rooms-button'),
                label: _count <= 1 ? 'Share' : 'Share to $_count rooms',
                busy: _busy,
                onPressed: ready ? _share : null,
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _roomRows(RoomSummary room) {
    final c = _choice(room.id);
    return [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          room.name,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
        subtitle: Text(
          '${room.memberCount} members',
          style: const TextStyle(color: Colors.white60),
        ),
        value: c.on,
        onChanged: (v) => setState(() => c.on = v),
      ),
      if (c.on)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Whole room')),
                  ButtonSegment(value: false, label: Text('Choose people')),
                ],
                selected: {c.wholeRoom},
                onSelectionChanged: (s) =>
                    setState(() => c.wholeRoom = s.first),
              ),
              if (!c.wholeRoom)
                StreamBuilder<List<RoomMember>>(
                  stream: _backend.members(room.id),
                  builder: (context, snap) => Wrap(
                    spacing: 8,
                    children: [
                      for (final m in snap.data ?? const <RoomMember>[])
                        if (m.uid != _backend.uid)
                          FilterChip(
                            label: Text(m.name),
                            selected: c.people.contains(m.uid),
                            onSelected: (on) => setState(
                              () => on
                                  ? c.people.add(m.uid)
                                  : c.people.remove(m.uid),
                            ),
                          ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      const Divider(color: Color(0xFF26323A)),
    ];
  }
}
