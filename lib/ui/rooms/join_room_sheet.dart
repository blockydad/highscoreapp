import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_backend.dart';
import '../../rooms/rooms_models.dart';
import '../../store.dart';
import '../premium.dart';

/// Asks for an invite code and joins. Returns the room id, or null.
Future<String?> showJoinRoomSheet(BuildContext context, AppStore store) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141C22),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _JoinSheet(store: store),
    );

class _JoinSheet extends StatefulWidget {
  const _JoinSheet({required this.store});

  final AppStore store;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String get _clean => cleanRoomCode(_code.text);

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = await widget.store.rooms.backend!.joinRoom(_clean);
      if (mounted) Navigator.of(context).pop(id);
    } on RoomsException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(
          22, 18, 22, 22 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Got a code?',
                style: TextStyle(fontFamily: 'Righteous', fontSize: 22, color: Colors.white)),
            const SizedBox(height: 14),
            TextField(
              key: const Key('join-code-field'),
              controller: _code,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9-]')),
                LengthLimitingTextInputFormatter(7),
              ],
              style: const TextStyle(
                  fontFamily: 'EightBitAtari', fontSize: 22, letterSpacing: 4, color: neonBlue),
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: 'ABC-123',
                errorText: _error,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (_clean.length == RoomLimits.codeLength) _join();
              },
            ),
            const SizedBox(height: 14),
            NeonButton(
              label: 'Join',
              busy: _busy,
              onPressed: _clean.length == RoomLimits.codeLength ? _join : null,
            ),
          ],
        ),
      );
}
