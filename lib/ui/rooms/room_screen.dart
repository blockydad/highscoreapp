import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../journal_icon.dart';
import '../premium.dart';
import 'create_room_screen.dart';
import 'rooms_widgets.dart';

/// One room: its high score boards and its members.
class RoomScreen extends StatelessWidget {
  const RoomScreen({super.key, required this.store, required this.roomId});

  final AppStore store;
  final String roomId;

  RoomsBackend get _backend => store.rooms.backend!;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RoomSummary>>(
      stream: _backend.rooms(),
      builder: (context, roomsSnap) {
        final room = roomsSnap.data?.where((r) => r.id == roomId).firstOrNull;
        if (roomsSnap.hasData && room == null) {
          // Left, removed, or the room was deleted.
          return Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              toolbarHeight: homeToolbarHeight,
            ),
            floatingActionButtonLocation:
                FloatingActionButtonLocation.centerFloat,
            floatingActionButton: backToJournalRow(),
            body: const Center(
              child: Text(
                "You're not in this room anymore.",
                style: TextStyle(color: Colors.white70),
              ),
            ),
          );
        }
        return StreamBuilder<List<RoomMember>>(
          stream: _backend.members(roomId),
          builder: (context, membersSnap) {
            final members = membersSnap.data ?? const <RoomMember>[];
            final names = {for (final m in members) m.uid: m.name};
            final owner = room != null && room.isOwner(_backend.uid ?? '');
            return DefaultTabController(
              length: 2,
              child: Scaffold(
                backgroundColor: const Color(0xFF0B0F13),
                appBar: AppBar(
                  backgroundColor: Colors.black,
                  foregroundColor: Colors.white,
                  toolbarHeight: homeToolbarHeight,
                  title: Text(room?.name ?? ''),
                  actions: [
                    if (room != null)
                      IconButton(
                        tooltip: 'Invite friends',
                        icon: const Icon(Icons.person_add_alt),
                        onPressed: () => _invite(context, room, owner),
                      ),
                    PopupMenuButton<String>(
                      key: const Key('room-menu'),
                      onSelected: (v) {
                        if (v == 'leave') _leave(context, owner, members);
                        if (v == 'edit' && room != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CreateRoomScreen(
                                store: store,
                                editing: room,
                              ),
                            ),
                          );
                        }
                      },
                      itemBuilder: (_) => [
                        if (owner)
                          const PopupMenuItem(
                            key: Key('room-edit'),
                            value: 'edit',
                            child: Text('Edit Room'),
                          ),
                        const PopupMenuItem(
                          value: 'leave',
                          child: Text('Leave room'),
                        ),
                      ],
                    ),
                  ],
                  bottom: const TabBar(
                    indicatorColor: neonBlue,
                    labelColor: neonBlue,
                    unselectedLabelColor: Colors.white60,
                    tabs: [
                      Tab(text: 'Boards'),
                      Tab(text: 'Members'),
                    ],
                  ),
                ),
                floatingActionButtonLocation:
                    FloatingActionButtonLocation.centerFloat,
                floatingActionButton: backToJournalRow(),
                body: TabBarView(
                  children: [
                    _Boards(backend: _backend, roomId: roomId, names: names),
                    _Members(
                      backend: _backend,
                      roomId: roomId,
                      members: members,
                      owner: owner,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _invite(BuildContext context, RoomSummary room, bool owner) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.all(16),
          child: SafeArea(
            child: StatefulBuilder(
              builder: (ctx, setState) {
                var code = room.code ?? '';
                return StreamBuilder<List<RoomSummary>>(
                  stream: _backend.rooms(),
                  builder: (ctx, snap) {
                    code =
                        snap.data
                            ?.where((r) => r.id == room.id)
                            .firstOrNull
                            ?.code ??
                        code;
                    return InviteCard(
                      room: room,
                      code: code,
                      onReset: owner
                          ? () async {
                              try {
                                await _backend.resetCode(room.id);
                              } on RoomsException catch (e) {
                                if (ctx.mounted) roomsSnack(ctx, e.message);
                              }
                            }
                          : null,
                    );
                  },
                );
              },
            ),
          ),
        ),
      );

  Future<void> _leave(
    BuildContext context,
    bool owner,
    List<RoomMember> members,
  ) async {
    // Back to the lobby once the room is left, handed over or deleted.
    final nav = Navigator.of(context);
    Future<void> run(Future<void> Function() action) async {
      try {
        await action();
        nav.pop();
      } on RoomsException catch (e) {
        if (context.mounted) roomsSnack(context, e.message);
      }
    }

    final others = members.where((m) => m.uid != _backend.uid).toList();
    if (!owner) {
      final ok = await _confirm(
        context,
        title: 'Leave this room?',
        body: 'Your shared scores are removed from it. '
            'They stay in your own Game Journal.',
        action: 'Leave',
      );
      if (ok) await run(() => _backend.leaveRoom(roomId));
      return;
    }
    if (others.isEmpty) {
      final ok = await _confirm(
        context,
        title: 'Leave and delete?',
        body: "You're the only member, so leaving deletes this room. "
            'Your scores stay in your own Game Journal.',
        action: 'Leave and delete',
      );
      if (ok) await run(() => _backend.deleteRoom(roomId));
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('owner-leave-dialog'),
        title: const Text('Leave this room?'),
        content: const Text(
          'Leaving this room will delete the room for all members. '
          'What would you like to do?',
        ),
        actionsOverflowDirection: VerticalDirection.down,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('owner-transfer'),
            onPressed: () => Navigator.pop(ctx, 'transfer'),
            child: const Text('Transfer Ownership'),
          ),
          TextButton(
            key: const Key('owner-delete'),
            onPressed: () => Navigator.pop(ctx, 'delete'),
            child: const Text('Leave and delete'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    if (choice == 'delete') {
      await run(() => _backend.deleteRoom(roomId));
    } else if (choice == 'transfer') {
      final heir = await Navigator.of(context).push<String>(
        MaterialPageRoute(builder: (_) => TransferOwnerScreen(members: others)),
      );
      if (heir != null) await run(() => _backend.transferAndLeave(roomId, heir));
    }
  }

  Future<bool> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;
}

/// Pick the member who takes over the room. "Transfer and leave" lights up
/// once someone is chosen, and pops with their uid.
class TransferOwnerScreen extends StatefulWidget {
  const TransferOwnerScreen({super.key, required this.members});

  final List<RoomMember> members;

  @override
  State<TransferOwnerScreen> createState() => _TransferOwnerScreenState();
}

class _TransferOwnerScreenState extends State<TransferOwnerScreen> {
  String? _picked;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0B0F13),
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          toolbarHeight: homeToolbarHeight,
          title: const Text('Transfer Ownership'),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text(
                  'Who should run this room after you leave?',
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ),
              Expanded(
                child: RadioGroup<String>(
                  groupValue: _picked,
                  onChanged: (v) => setState(() => _picked = v),
                  child: ListView(
                    children: [
                      for (final m in widget.members)
                        RadioListTile<String>(
                          key: Key('heir-${m.uid}'),
                          value: m.uid,
                          activeColor: neonBlue,
                          title: Text(
                            m.name,
                            style: const TextStyle(
                              fontFamily: 'Righteous',
                              fontSize: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    NeonButton(
                      key: const Key('transfer-and-leave'),
                      label: 'Transfer and leave',
                      onPressed: _picked == null
                          ? null
                          : () => Navigator.of(context).pop(_picked),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      key: const Key('transfer-cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: neonBlue, width: 2),
                        minimumSize: const Size.fromHeight(52),
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontFamily: 'Righteous',
                          fontSize: 17,
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _Boards extends StatelessWidget {
  const _Boards({
    required this.backend,
    required this.roomId,
    required this.names,
  });

  final RoomsBackend backend;
  final String roomId;
  final Map<String, String> names;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SharedScore>>(
      stream: backend.scores(roomId),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Could not load scores: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final boards = Board.fromScores(snap.data!);
        if (boards.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'No scores yet. Open a game in your journal and tap the '
                'Game Rooms button on a score to share it here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ),
          );
        }
        final me = backend.uid;
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            16,
            14,
            16,
            backToJournalPadding(context),
          ),
          itemCount: boards.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (context, i) {
            final b = boards[i];
            final lead = b.top.uid == me;
            final mineIndex = b.entries.indexWhere((e) => e.uid == me);
            final tag = lead
                ? 'YOU LEAD'
                : mineIndex > 0
                ? 'BEATEN'
                : null;
            final sub = [
              b.systemName,
              if (b.mode != null) b.mode!,
              if (b.difficulty != null) b.difficulty!,
            ].join(' · ');
            return GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      SharedBoxArt(
                        systemKey: b.top.systemKey,
                        artFile: b.artFile,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.gameTitle,
                              style: const TextStyle(
                                fontFamily: 'Righteous',
                                fontSize: 20,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              sub,
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (tag != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: lead ? neonBlue : const Color(0xFFFFD38A),
                            ),
                          ),
                          child: AtariLabel(
                            tag,
                            size: 9,
                            color: lead ? neonBlue : const Color(0xFFFFD38A),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ArcadeTable(board: b, names: names, me: me),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Members extends StatelessWidget {
  const _Members({
    required this.backend,
    required this.roomId,
    required this.members,
    required this.owner,
  });

  final RoomsBackend backend;
  final String roomId;
  final List<RoomMember> members;
  final bool owner;

  @override
  Widget build(BuildContext context) {
    final sorted = [...members]
      ..sort(
        (a, b) => a.isOwner == b.isOwner
            ? a.name.compareTo(b.name)
            : (a.isOwner ? -1 : 1),
      );
    return ListView(
      padding: EdgeInsets.only(top: 8, bottom: backToJournalPadding(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: AtariLabel(
            '${members.length} of ${RoomLimits.maxMembers} players',
          ),
        ),
        for (final m in sorted)
          ListTile(
            leading: CircleAvatar(
              backgroundColor: neonBlue,
              foregroundColor: Colors.black,
              child: Text(m.name.isEmpty ? '?' : m.name[0]),
            ),
            title: Text(
              m.uid == backend.uid ? '${m.name} (you)' : m.name,
              style: const TextStyle(color: Colors.white),
            ),
            subtitle: m.isOwner
                ? const Text('Owner', style: TextStyle(color: Colors.white60))
                : null,
            trailing: owner && m.uid != backend.uid
                ? IconButton(
                    tooltip: 'Remove ${m.name}',
                    icon: const Icon(
                      Icons.person_remove_alt_1_outlined,
                      color: Colors.white70,
                    ),
                    onPressed: () => _remove(context, m),
                  )
                : null,
          ),
      ],
    );
  }

  Future<void> _remove(BuildContext context, RoomMember m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${m.name}?'),
        content: const Text('Their shared scores leave the room with them.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await backend.removeMember(roomId, m.uid);
    } on RoomsException catch (e) {
      if (context.mounted) roomsSnack(context, e.message);
    }
  }
}
