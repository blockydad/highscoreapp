import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../premium.dart';
import 'hand_over_rooms_screen.dart';
import 'rooms_screen.dart';
import 'couch_plus_icon.dart';

/// The Game Rooms part of Settings: the account (sign out, delete) when
/// Firebase is set up, or the offline preview switch when it isn't.
class GameRoomsSettings extends StatelessWidget {
  const GameRoomsSettings({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    final rooms = store.rooms;
    return ListenableBuilder(
      listenable: rooms,
      builder: (context, _) {
        final backend = rooms.backend;
        return Column(
          children: [
            if (rooms.previewOffered)
              SwitchListTile(
                key: const Key('rooms-preview-switch'),
                secondary: const CouchPlusIcon(),
                title: const Text('Game Rooms preview'),
                subtitle: Text(
                  rooms.configured
                      ? 'Use sample rooms kept on this phone instead of your '
                            'real Game Rooms, for testing. Nothing is sent '
                            'anywhere. Turn off to go back to your real rooms.'
                      : 'Try Game Rooms with sample rooms kept on this phone. '
                            'Nothing is sent anywhere.',
                ),
                value: rooms.preview,
                onChanged: rooms.setPreview,
              ),
            if (backend != null)
              ListTile(
                key: const Key('rooms-entry'),
                leading: const CouchPlusIcon(),
                title: const Row(
                  children: [
                    Flexible(child: Text('Game Rooms')),
                    SizedBox(width: 8),
                    PremiumTag(small: true),
                  ],
                ),
                subtitle: Text(
                  backend.uid == null
                      ? 'Share chosen scores with friends.'
                      : 'Signed in as ${backend.playerName ?? 'a new player'}.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openGameRooms(context, store),
                // Hidden: shows the sample-room preview switch for testing.
                onLongPress: rooms.configured ? rooms.unlockPreview : null,
              ),
            if (backend != null && backend.uid != null)
              ListTile(
                key: const Key('rooms-delete-account'),
                leading: const Icon(Icons.person_off_outlined),
                title: const Text('Delete Game Rooms account'),
                subtitle: const Text(
                  'Removes you from every room and deletes your shared scores. '
                  'Your journal on this phone is not touched.',
                ),
                onTap: () => _delete(context, backend),
              ),
            const Divider(),
          ],
        );
      },
    );
  }

  Future<void> _delete(BuildContext context, RoomsBackend backend) async {
    // Rooms the player owns that other people are in would be deleted too.
    final me = backend.uid;
    List<RoomSummary> owned = const [];
    try {
      owned = [
        for (final r in await backend.rooms().first)
          if (me != null && r.isOwner(me) && r.memberCount > 1) r,
      ];
    } catch (_) {
      // Can't list rooms: fall back to the plain warning below.
    }
    if (!context.mounted) return;
    Map<String, String>? heirs;
    if (owned.isEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete your Game Rooms account?'),
          content: const Text(
            'You leave every room, your shared scores are deleted, and your '
            'sign-in is removed. This cannot be undone. Your journal stays '
            'on this phone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    } else {
      final n = owned.length;
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('delete-owned-rooms-warning'),
          title: Text(n == 1 ? 'You own a room' : 'You own $n rooms'),
          content: Text(
            'Deleting your account also deletes '
            '${n == 1 ? 'this room' : 'these rooms'} for everyone in them: '
            '${owned.map((r) => r.name).join(', ')}. '
            'Their members will be told you deleted '
            '${n == 1 ? 'it' : 'them'}.\n\n'
            'You can choose a new owner for each room first, so '
            '${n == 1 ? 'it carries' : 'they carry'} on without you.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              key: const Key('delete-with-rooms'),
              onPressed: () => Navigator.pop(ctx, 'delete'),
              child: Text(n == 1 ? 'Delete room too' : 'Delete rooms too'),
            ),
            FilledButton(
              key: const Key('choose-new-owners'),
              onPressed: () => Navigator.pop(ctx, 'hand-over'),
              child: const Text('Choose new owners'),
            ),
          ],
        ),
      );
      if (choice == null || !context.mounted) return;
      if (choice == 'hand-over') {
        heirs = await Navigator.of(context).push<Map<String, String>>(
          MaterialPageRoute(
            builder: (_) => HandOverRoomsScreen(backend: backend, rooms: owned),
          ),
        );
        if (heirs == null) return;
      }
    }
    try {
      if (heirs != null) {
        for (final e in heirs.entries) {
          await backend.transferAndLeave(e.key, e.value);
        }
      } else {
        // Delete owned rooms one by one first, so they are never quietly
        // handed to someone else, whatever server version is running.
        for (final r in owned) {
          await backend.deleteRoom(r.id);
        }
      }
      await backend.deleteAccount();
      store.rooms.changed();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Game Rooms account deleted.')),
        );
      }
    } on RoomsException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}
