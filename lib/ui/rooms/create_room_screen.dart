import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../journal_icon.dart';
import '../premium.dart';
import 'rooms_widgets.dart';

/// Name and marquee color for a new room. Pops with the created room after
/// the "Room ready" screen. With [editing], the owner changes an existing
/// room's name and color instead.
class CreateRoomScreen extends StatefulWidget {
  const CreateRoomScreen({super.key, required this.store, this.editing});

  final AppStore store;
  final RoomSummary? editing;

  @override
  State<CreateRoomScreen> createState() => _CreateRoomScreenState();
}

class _CreateRoomScreenState extends State<CreateRoomScreen> {
  late final _name = TextEditingController(text: widget.editing?.name);
  late int _color =
      widget.editing != null && roomColors.contains(widget.editing!.color)
      ? widget.editing!.color
      : roomColors.first;
  late String _font = widget.editing?.style.safe.font ?? 'righteous';
  late String _effect = widget.editing?.style.safe.effect ?? 'plain';
  bool _busy = false;

  RoomStyle get _style => RoomStyle(font: _font, effect: _effect);

  bool get _editing => widget.editing != null;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await widget.store.rooms.backend!.updateRoom(
        widget.editing!.id,
        name: _clean,
        color: _color,
        style: _style,
      );
      if (mounted) Navigator.of(context).pop();
    } on RoomsException catch (e) {
      if (mounted) roomsSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _clean => _name.text.trim();

  Future<void> _create() async {
    setState(() => _busy = true);
    try {
      final room = await widget.store.rooms.backend!.createRoom(
        name: _clean,
        color: _color,
        style: _style,
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => RoomReadyScreen(room: room)),
      );
      if (mounted) Navigator.of(context).pop(room);
    } on RoomsException catch (e) {
      if (mounted) roomsSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _clean.isEmpty ? 'Your room' : _clean;
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F13),
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        toolbarHeight: homeToolbarHeight,
        leading: const CloseButton(),
        title: Text(_editing ? 'Edit room' : 'Create a room'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(),
      body: SafeArea(
        child: ListView(
          key: const Key('room-form'),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            backToJournalPadding(context),
          ),
          children: [
            const AtariLabel('Room name'),
            const SizedBox(height: 8),
            TextField(
              key: const Key('room-name-field'),
              controller: _name,
              autofocus: !_editing,
              maxLength: RoomLimits.maxRoomName,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 19, color: Colors.white),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Saturday Arcade Club',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            const AtariLabel('Marquee color'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 10,
              children: [
                for (final c in roomColors)
                  Semantics(
                    button: true,
                    selected: c == _color,
                    label: 'Color ${roomColors.indexOf(c) + 1}',
                    child: GestureDetector(
                      onTap: () => setState(() => _color = c),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c == _color ? Colors.white : Colors.black,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            const AtariLabel('Name plate font'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in plateFonts)
                  ChoiceChip(
                    key: Key('plate-font-${f.id}'),
                    selected: f.id == _font,
                    showCheckmark: false,
                    selectedColor: neonBlue.withValues(alpha: 0.25),
                    label: Text(
                      f.label,
                      style: TextStyle(
                        fontFamily: f.family,
                        fontSize: f.id == 'pressstart' || f.id == 'silkscreen'
                            ? 11
                            : 15,
                        color: Colors.white,
                      ),
                    ),
                    onSelected: (_) => setState(() => _font = f.id),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const AtariLabel('Effect'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in plateEffects)
                  ChoiceChip(
                    key: Key('plate-effect-$e'),
                    selected: e == _effect,
                    showCheckmark: false,
                    selectedColor: neonBlue.withValues(alpha: 0.25),
                    label: Text(
                      e[0].toUpperCase() + e.substring(1),
                      style: const TextStyle(color: Colors.white),
                    ),
                    onSelected: (_) => setState(() => _effect = e),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            const AtariLabel('Preview'),
            const SizedBox(height: 8),
            GlassCard(
              marquee: Color(_color),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RoomNamePlate(
                    key: const Key('plate-preview'),
                    name: preview,
                    color: Color(_color),
                    style: _style,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _editing
                        ? "${widget.editing!.memberCount} "
                              "member${widget.editing!.memberCount == 1 ? '' : 's'}"
                              " · you're the owner"
                        : "1 member · you're the owner",
                    style: TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                ],
              ),
            ),
            if (!_editing) ...[
              const SizedBox(height: 22),
              const AtariLabel('Room rules'),
              const SizedBox(height: 8),
              const Text(
                '· Up to ${RoomLimits.maxMembers} members, all with Premium\n'
                '· Members see only the scores you share with them\n'
                '· You can remove members or reset the invite code anytime',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 15,
                  height: 1.6,
                ),
              ),
            ],
            const SizedBox(height: 28),
            NeonButton(
              key: const Key('create-room-button'),
              label: _editing ? 'Save changes' : 'Create room',
              busy: _busy,
              onPressed: _clean.isEmpty ? null : (_editing ? _save : _create),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Room ready!": the invite code and ways to send it.
class RoomReadyScreen extends StatelessWidget {
  const RoomReadyScreen({super.key, required this.room});

  final RoomSummary room;

  @override
  Widget build(BuildContext context) {
    final code = room.code ?? '';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        toolbarHeight: homeToolbarHeight,
        leading: const CloseButton(),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(),
      body: WoodBackground(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              18,
              24,
              18,
              backToJournalPadding(context),
            ),
            children: [
              Text(
                'ROOM READY!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'EightBitAtari',
                  fontSize: 22,
                  letterSpacing: 3,
                  color: neonBlue,
                  shadows: [
                    Shadow(
                      color: neonBlue.withValues(alpha: 0.8),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
              NeonHeading(room.name, size: 24),
              InviteCard(room: room, code: code),
              const SizedBox(height: 16),
              const Text(
                'Find it anytime from the Game Rooms button at the top of '
                'your Game Journal.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFFF0E6CC),
                  fontSize: 14,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The invite code with Send and (when given) Reset.
class InviteCard extends StatelessWidget {
  const InviteCard({
    super.key,
    required this.room,
    required this.code,
    this.onReset,
    this.onOpen,
  });

  final RoomSummary room;
  final String code;
  final VoidCallback? onReset;
  final VoidCallback? onOpen;

  static String message(RoomSummary room, String code) =>
      'Join my Game Room "${room.name}" in Attract Mode. '
      'Open Game Rooms, tap Join with a code, and enter ${formatRoomCode(code)}.';

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
    child: Column(
      children: [
        const Text(
          'Invite your friends',
          style: TextStyle(
            fontFamily: 'Righteous',
            fontSize: 18,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'They need Premium to join.',
          style: TextStyle(color: Colors.white60, fontSize: 13),
        ),
        const SizedBox(height: 16),
        RoomCodeTiles(code),
        const SizedBox(height: 18),
        NeonButton(
          label: 'Send the code',
          onPressed: () => SharePlus.instance.share(
            ShareParams(text: message(room, code), subject: room.name),
          ),
        ),
        if (onOpen != null) ...[
          const SizedBox(height: 12),
          NeonOutlineButton(label: 'Open the room', onPressed: onOpen),
        ],
        if (onReset != null) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            icon: const Icon(Icons.refresh, color: neonBlue, size: 18),
            label: const Text('Reset code', style: TextStyle(color: neonBlue)),
            onPressed: onReset,
          ),
        ],
      ],
    ),
  );
}
