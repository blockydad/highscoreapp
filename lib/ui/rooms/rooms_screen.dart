import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../journal_icon.dart';
import '../premium.dart';
import '../settings_screen.dart';
import 'create_room_screen.dart';
import 'join_room_sheet.dart';
import 'room_screen.dart';
import 'rooms_widgets.dart';
import 'couch_plus_icon.dart';

/// The Game Rooms button for the home screen's top bar.
class GameRoomsButton extends StatelessWidget {
  const GameRoomsButton({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) => Transform.translate(
    // Level with the gear: the couch's drawing sits a touch high.
    offset: const Offset(0, 1),
    child: IconButton(
      key: const Key('game-rooms-button'),
      icon: const CouchPlusIcon(),
      tooltip: 'Game Rooms',
      onPressed: () => openGameRooms(context, store),
    ),
  );
}

Future<void> openGameRooms(BuildContext context, AppStore store) =>
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => RoomsScreen(store: store)));

/// Game Rooms home: the Premium gate, sign-in, then the list of rooms.
class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key, required this.store});

  final AppStore store;

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  bool _busy = false;
  bool _restored = false;

  RoomsBackend get _backend => widget.store.rooms.backend!;

  @override
  void initState() {
    super.initState();
    _backend.restore().whenComplete(() {
      if (mounted) setState(() => _restored = true);
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on RoomsException catch (e) {
      if (mounted) roomsSnack(context, e.message);
    } catch (e) {
      if (mounted) roomsSnack(context, 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
      widget.store.rooms.changed();
    }
  }

  Future<void> _create() async {
    final room = await Navigator.of(context).push<RoomSummary>(
      MaterialPageRoute(builder: (_) => CreateRoomScreen(store: widget.store)),
    );
    if (room != null && mounted) {
      _backend.registerForPush().catchError((_) {});
      await _open(room.id);
    }
  }

  Future<void> _join() async {
    final roomId = await showJoinRoomSheet(context, widget.store);
    if (roomId != null && mounted) {
      _backend.registerForPush().catchError((_) {});
      await _open(roomId);
    }
  }

  Future<void> _open(String roomId) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RoomScreen(store: widget.store, roomId: roomId),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, widget.store.rooms]),
      builder: (context, _) {
        final signedIn = _backend.uid != null;
        final named = _backend.playerName != null;
        final premium = widget.store.isPremium;
        final Widget body;
        if (!premium) {
          body = _Locked(store: widget.store);
        } else if (!_restored) {
          body = const Center(child: CircularProgressIndicator());
        } else if (!signedIn || !named) {
          body = _SignIn(
            busy: _busy,
            signedIn: signedIn,
            demo: _backend.isDemo,
            onSignIn: () => _run(_backend.signIn),
            onName: (n) => _run(() => _backend.setPlayerName(n)),
          );
        } else {
          body = _RoomList(
            backend: _backend,
            onCreate: _create,
            onJoin: _join,
            onOpen: _open,
          );
        }
        return Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            toolbarHeight: homeToolbarHeight,
            title: const Text('Game Rooms'),
            actions: [
              // The lobby's only button: a gear with Settings and, when
              // signed in, Sign Out of Game Rooms.
              PopupMenuButton<String>(
                key: const Key('rooms-gear-menu'),
                tooltip: 'Settings',
                icon: const Icon(Icons.settings),
                onSelected: (v) {
                  if (v == 'settings') {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(store: widget.store),
                      ),
                    );
                  } else if (v == 'out') {
                    _run(_backend.signOut);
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
                  if (premium && signedIn)
                    const PopupMenuItem(
                      key: Key('rooms-sign-out'),
                      value: 'out',
                      child: ListTile(
                        leading: Icon(Icons.logout),
                        title: Text('Sign Out of Game Rooms'),
                      ),
                    ),
                ],
              ),
            ],
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: backToJournalRow(
            action: premium && signedIn && named
                ? FloatingActionButton(
                    key: const Key('create-room-fab'),
                    tooltip: 'Create a room',
                    backgroundColor: Colors.black,
                    foregroundColor: neonBlue,
                    shape: const CircleBorder(
                      side: BorderSide(color: neonBlue, width: 2.5),
                    ),
                    onPressed: _create,
                    child: const Icon(Icons.add, size: 32),
                  )
                : null,
          ),
          body: WoodBackground(child: SafeArea(child: body)),
        );
      },
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked({required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(18, 0, 18, backToJournalPadding(context)),
    children: [
      const NeonHeading('Game Rooms', matchHome: true),
      GlassCard(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const PremiumTag(color: neonBlue),
            const SizedBox(height: 12),
            const Text(
              'Unlock Game Rooms',
              style: TextStyle(
                fontFamily: 'Righteous',
                fontSize: 24,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Create and join rooms, share chosen scores with chosen '
              'friends, and get pinged when someone beats you.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
            const SizedBox(height: 18),
            NeonButton(
              label: 'Unlock Premium',
              onPressed: () =>
                  showUpgradePrompt(context, store, PremiumFeature.gameRooms),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SignIn extends StatefulWidget {
  const _SignIn({
    required this.busy,
    required this.signedIn,
    required this.demo,
    required this.onSignIn,
    required this.onName,
  });

  final bool busy;
  final bool signedIn;
  final bool demo;
  final VoidCallback onSignIn;
  final ValueChanged<String> onName;

  @override
  State<_SignIn> createState() => _SignInState();
}

class _SignInState extends State<_SignIn> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _clean => _name.text.trim().toUpperCase();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(18, 0, 18, backToJournalPadding(context)),
      children: [
        const NeonHeading('Game Rooms', matchHome: true),
        GlassCard(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(
                child: CouchPlusIcon(
                  size: 56,
                  color: neonBlue,
                  plusColor: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                widget.signedIn
                    ? 'Pick your room name'
                    : 'Sign in to join the fun',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Righteous',
                  fontSize: 23,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Game Rooms need an account so friends can find your shared '
                'scores. Only Game Rooms use it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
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
                        'Your journal, photos and scores stay on this phone. '
                        'Only scores you choose to share go to a room.',
                        style: TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (!widget.signedIn)
                FilledButton.icon(
                  key: const Key('rooms-sign-in'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black87,
                    minimumSize: const Size.fromHeight(52),
                    textStyle: const TextStyle(
                      fontFamily: 'Righteous',
                      fontSize: 18,
                    ),
                  ),
                  icon: const Text(
                    'G',
                    style: TextStyle(
                      color: Color(0xFF4285F4),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  label: Text(
                    widget.demo ? 'Continue (preview)' : 'Continue with Google',
                  ),
                  onPressed: widget.busy ? null : widget.onSignIn,
                )
              else ...[
                const AtariLabel('Your name in rooms'),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('rooms-name-field'),
                  controller: _name,
                  autofocus: true,
                  maxLength: RoomLimits.maxPlayerName,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(
                    fontFamily: 'EightBitAtari',
                    letterSpacing: 3,
                    color: Colors.white,
                  ),
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    helperText: 'Shown on high score tables.',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                NeonButton(
                  label: 'Save',
                  busy: widget.busy,
                  onPressed: _clean.isEmpty
                      ? null
                      : () => widget.onName(_clean),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _RoomList extends StatelessWidget {
  const _RoomList({
    required this.backend,
    required this.onCreate,
    required this.onJoin,
    required this.onOpen,
  });

  final RoomsBackend backend;
  final VoidCallback onCreate;
  final VoidCallback onJoin;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<RoomSummary>>(
      stream: backend.rooms(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text(
              'Could not load rooms: ${snap.error}',
              style: const TextStyle(color: Colors.white),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rooms = snap.data!;
        return ListView(
          padding: EdgeInsets.fromLTRB(
            18,
            0,
            18,
            backToJournalPadding(context),
          ),
          children: [
            const NeonHeading('Game Rooms', matchHome: true),
            if (rooms.isEmpty)
              _Empty(onCreate: onCreate, onJoin: onJoin)
            else ...[
              for (final r in rooms)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GlassCard(
                    marquee: Color(r.color),
                    onTap: () => onOpen(r.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.name,
                          style: const TextStyle(
                            fontFamily: 'Righteous',
                            fontSize: 22,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${r.memberCount} member${r.memberCount == 1 ? '' : 's'}'
                          '${r.isOwner(backend.uid ?? '') ? ' · you own it' : ''}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Center(
                child: SizedBox(
                  width: 240,
                  child: NeonOutlineButton(
                    label: 'Join with a code',
                    icon: Icons.tag,
                    onPressed: onJoin,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onCreate, required this.onJoin});

  final VoidCallback onCreate;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
    child: Column(
      children: [
        const AtariLabel('Player 1 ready', color: neonBlue, size: 10),
        const SizedBox(height: 14),
        Text(
          'NO ROOMS\nYET',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'EightBitAtari',
            fontSize: 20,
            height: 1.5,
            letterSpacing: 3,
            color: neonBlue,
            shadows: [
              Shadow(color: neonBlue.withValues(alpha: 0.7), blurRadius: 10),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Start a room for your friends, or join one with a code someone '
          'sent you.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70, fontSize: 15),
        ),
        const SizedBox(height: 22),
        NeonButton(label: 'Create a room', onPressed: onCreate),
        const SizedBox(height: 12),
        NeonOutlineButton(
          label: 'Join with a code',
          icon: Icons.tag,
          onPressed: onJoin,
        ),
      ],
    ),
  );
}
