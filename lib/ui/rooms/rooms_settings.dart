import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../store.dart';
import '../premium.dart';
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
            if (!rooms.configured)
              SwitchListTile(
                key: const Key('rooms-preview-switch'),
                secondary: const CouchPlusIcon(),
                title: const Text('Game Rooms preview'),
                subtitle: const Text(
                  'Try Game Rooms with sample rooms kept on this phone. '
                  'Nothing is sent anywhere.',
                ),
                value: rooms.preview,
                onChanged: rooms.setPreview,
              ),
            if (backend != null)
              ListTile(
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
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your Game Rooms account?'),
        content: const Text(
          'You leave every room, your shared scores are deleted, and your '
          'sign-in is removed. This cannot be undone. Your journal stays on '
          'this phone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await backend.deleteAccount();
      store.rooms.changed();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Game Rooms account deleted.')),
        );
      }
    } on RoomsException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}
