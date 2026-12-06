import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../db.dart';
import '../models.dart';
import '../repository.dart';
import '../services/home_widgets.dart';
import '../services/media_paths.dart';
import '../theme.dart';

const Color _blue = Color(0xFF7FE3FF);

/// Setup screen shown when a High Score Marquee widget is added (or
/// reconfigured): pick one system, or All systems, then ADD WIDGET.
class WidgetConfigScreen extends StatefulWidget {
  const WidgetConfigScreen({
    super.key,
    required this.systems,
    this.initialKey,
    required this.onDone,
  });

  /// Systems to choose from, in the app's order.
  final List<RetroSystem> systems;

  /// The current choice when reconfiguring; null means All systems.
  final String? initialKey;

  /// Called with the chosen system key, or null for All systems.
  final Future<void> Function(String? systemKey) onDone;

  @override
  State<WidgetConfigScreen> createState() => _WidgetConfigScreenState();
}

class _WidgetConfigScreenState extends State<WidgetConfigScreen> {
  late String? _key = widget.initialKey;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final muted = Colors.blueGrey.shade200;
    Widget row(String? key, String label, {String? note}) {
      final on = _key == key;
      return InkWell(
        onTap: () => setState(() => _key = key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0xFF1C2730))),
          ),
          child: Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: on ? _blue : const Color(0xFF6F8796),
                    width: 2,
                  ),
                  boxShadow: on
                      ? [
                          BoxShadow(
                            color: _blue.withValues(alpha: 0.6),
                            blurRadius: 8,
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: on
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: _blue,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 16,
                    color: on ? _blue : Colors.white,
                  ),
                ),
              ),
              if (note != null)
                Text(
                  note,
                  style: TextStyle(
                    fontFamily: 'Roboto',
                    fontSize: 12,
                    color: muted,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0B0F13),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0B0F13),
        title: const Text('High Score Marquee'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: Container(
            height: 4,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_blue, Color(0xFF2A4452)],
              ),
            ),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(
              'Shows your best scores on the home screen, one game at a time.',
              style: TextStyle(fontFamily: 'Roboto', fontSize: 13, color: muted),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Text(
              'SELECT SYSTEM',
              style: TextStyle(
                fontFamily: 'EightBitAtari',
                fontSize: 10,
                letterSpacing: 2,
                color: _blue,
                shadows: [Shadow(color: _blue, blurRadius: 6)],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                row(null, 'All systems', note: 'Rotates through every system'),
                for (final s in widget.systems)
                  row(HomeWidgets.systemKey(s), s.name),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Center(
                child: OutlinedButton(
                  key: const Key('addWidget'),
                  onPressed: _saving
                      ? null
                      : () async {
                          setState(() => _saving = true);
                          await widget.onDone(_key);
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _blue,
                    side: const BorderSide(color: _blue, width: 2),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 14,
                    ),
                  ),
                  child: const Text(
                    'ADD WIDGET',
                    style: TextStyle(
                      fontFamily: 'EightBitAtari',
                      fontSize: 12,
                      letterSpacing: 1,
                      shadows: [Shadow(color: _blue, blurRadius: 6)],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const MethodChannel _configChannel = MethodChannel('attractmode/widget_config');

/// Entry point for the marquee's setup activity (see
/// MarqueeConfigActivity.kt).
Future<void> runWidgetConfig() async {
  WidgetsFlutterBinding.ensureInitialized();
  await MediaPaths.init();
  final repo = AppRepository(await openAppDatabase());
  final systems = await repo.getSystems();
  String? current;
  try {
    current = await _configChannel.invokeMethod<String>('current');
  } catch (_) {}
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: WidgetConfigScreen(
        systems: systems,
        initialKey: current,
        onDone: (key) async {
          await HomeWidgets.publish(repo);
          await _configChannel.invokeMethod<void>('done', {'system': key});
        },
      ),
    ),
  );
}
