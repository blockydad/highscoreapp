import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import 'rooms_widgets.dart' show homeToolbarHeight;
import '../premium.dart';

/// Before deleting a Game Rooms account: pick a new owner for every room the
/// player owns. Pops with room id -> new owner uid once each room has one.
class HandOverRoomsScreen extends StatefulWidget {
  const HandOverRoomsScreen({
    super.key,
    required this.backend,
    required this.rooms,
  });

  final RoomsBackend backend;
  final List<RoomSummary> rooms;

  @override
  State<HandOverRoomsScreen> createState() => _HandOverRoomsScreenState();
}

class _HandOverRoomsScreenState extends State<HandOverRoomsScreen> {
  final Map<String, List<RoomMember>> _members = {};
  final Map<String, String> _heirs = {};

  @override
  void initState() {
    super.initState();
    for (final r in widget.rooms) {
      widget.backend.members(r.id).first.then((all) {
        if (!mounted) return;
        setState(() => _members[r.id] = [
              for (final m in all)
                if (m.uid != widget.backend.uid) m,
            ]);
      });
    }
  }

  bool get _ready => widget.rooms.every((r) => _heirs.containsKey(r.id));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0B0F13),
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          toolbarHeight: homeToolbarHeight,
          title: const Text('Choose new owners'),
        ),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text(
                  'Pick who runs each room after you go. Each new owner is '
                  'notified, and the rooms carry on without you.',
                  style: TextStyle(color: Colors.white70, fontSize: 15),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    for (final r in widget.rooms)
                      Card(
                        color: const Color(0xFF141C22),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.name,
                                style: TextStyle(
                                  fontFamily: 'Righteous',
                                  fontSize: 20,
                                  color: Color(r.color),
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (_members[r.id] == null)
                                const LinearProgressIndicator()
                              else
                                DropdownButton<String>(
                                  key: Key('heir-for-${r.id}'),
                                  isExpanded: true,
                                  dropdownColor: const Color(0xFF141C22),
                                  hint: const Text(
                                    'Choose a new owner',
                                    style: TextStyle(color: Colors.white54),
                                  ),
                                  value: _heirs[r.id],
                                  items: [
                                    for (final m in _members[r.id]!)
                                      DropdownMenuItem(
                                        value: m.uid,
                                        child: Text(
                                          m.name,
                                          style: const TextStyle(
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) => setState(() {
                                    if (v != null) _heirs[r.id] = v;
                                  }),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: NeonButton(
                  key: const Key('hand-over-and-delete'),
                  label: 'Hand over and delete account',
                  onPressed: _ready
                      ? () => Navigator.of(context).pop(Map.of(_heirs))
                      : null,
                ),
              ),
            ],
          ),
        ),
      );
}
