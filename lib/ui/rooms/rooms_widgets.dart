import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../rooms/rooms_models.dart';
import '../../services/libretro_boxart_service.dart';
import '../premium.dart';
import '../system_carousel.dart';

/// Burl woodgrain behind Game Rooms screens, as on the home screen.
class WoodBackground extends StatelessWidget {
  const WoodBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const Image(
        image: AssetImage('assets/images/burl.jpg'),
        fit: BoxFit.cover,
      ),
      child,
    ],
  );
}

/// A title between two glowing electric-blue rules.
class NeonHeading extends StatelessWidget {
  const NeonHeading(
    this.text, {
    super.key,
    this.size = 26,
    this.matchHome = false,
  });

  final String text;
  final double size;

  /// Sit exactly where "Game Journal" sits on the home screen: centred in
  /// the band between the title bar and the top of the home cards.
  final bool matchHome;

  /// Height of that band for a screen with the home screen's 64dp title bar.
  static double homeBandHeight(BuildContext context) {
    // Read the window itself: inside a Scaffold body the status bar inset
    // has already been removed from MediaQuery, which would make the band
    // too tall and the heading sit too low.
    final view = View.of(context);
    final size = view.physicalSize / view.devicePixelRatio;
    final top = view.viewPadding.top / view.devicePixelRatio;
    return SystemCarousel.cardTopFor(size.height - top - homeToolbarHeight);
  }

  @override
  Widget build(BuildContext context) {
    Widget rule() => Expanded(
      child: Container(
        height: 2,
        decoration: BoxDecoration(
          color: neonBlue,
          boxShadow: [
            BoxShadow(color: neonBlue.withValues(alpha: 0.6), blurRadius: 6),
          ],
        ),
      ),
    );
    final heading = Semantics(
      header: true,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 28,
          vertical: matchHome ? 0 : 18,
        ),
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              rule(),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.max(0, c.maxWidth - 48),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontFamily: 'Righteous',
                        fontSize: size,
                        height: 1.0,
                        color: Colors.white,
                        shadows: const [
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
    if (!matchHome) return heading;
    return SizedBox(
      height: homeBandHeight(context),
      child: Center(child: heading),
    );
  }
}

/// The home screen's title bar height; Game Rooms screens use the same.
const double homeToolbarHeight = 64;

/// A dark CRT-glass card with a cream edge and an optional marquee strip.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.marquee,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;

  /// Color of the thin strip across the top, as on the mockups.
  final Color? marquee;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cream, width: 2),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D1418), Colors.black],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x99000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (marquee != null)
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: marquee,
                      boxShadow: [BoxShadow(color: marquee!, blurRadius: 8)],
                    ),
                  ),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small spaced-out caps label in the Atari font.
class AtariLabel extends StatelessWidget {
  const AtariLabel(
    this.text, {
    super.key,
    this.color = Colors.white60,
    this.size = 11,
  });

  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: TextStyle(
      fontFamily: 'EightBitAtari',
      fontSize: size,
      letterSpacing: 2,
      color: color,
    ),
  );
}

/// An outlined electric-blue button on black, as used for secondary actions.
class NeonOutlineButton extends StatelessWidget {
  const NeonOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(52),
      side: const BorderSide(color: neonBlue, width: 2),
      textStyle: const TextStyle(fontFamily: 'Righteous', fontSize: 18),
    ),
    icon: icon == null ? null : Icon(icon, color: neonBlue),
    label: Text(label),
    onPressed: onPressed,
  );
}

/// The invite code as glowing tiles, split into two groups of three.
class RoomCodeTiles extends StatelessWidget {
  const RoomCodeTiles(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    Widget tile(String c) => Container(
      width: 40,
      height: 54,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: neonBlue, width: 2),
        boxShadow: [
          BoxShadow(color: neonBlue.withValues(alpha: 0.35), blurRadius: 10),
        ],
      ),
      child: Text(
        c,
        style: const TextStyle(
          fontFamily: 'EightBitAtari',
          fontSize: 24,
          color: neonBlue,
        ),
      ),
    );
    final chars = code.split('');
    return Semantics(
      label: 'Room code ${chars.join(' ')}',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < chars.length; i++) ...[
              if (i == 3)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '-',
                    style: TextStyle(color: Colors.white54, fontSize: 24),
                  ),
                ),
              tile(chars[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Public box art for a shared score, fetched by this phone from the
/// libretro-thumbnails collection. Never a user's own image.
class SharedBoxArt extends StatelessWidget {
  const SharedBoxArt({
    super.key,
    required this.systemKey,
    required this.artFile,
    this.size = 56,
  });

  final String? systemKey;
  final String? artFile;
  final double size;

  static String? urlFor(String? systemKey, String? artFile) {
    final repo = LibretroBoxArtService.repos[systemKey];
    if (repo == null || artFile == null) return null;
    return 'https://raw.githubusercontent.com/libretro-thumbnails/$repo/master/'
        'Named_Boxarts/${Uri.encodeComponent(artFile)}';
  }

  @override
  Widget build(BuildContext context) {
    final url = urlFor(systemKey, artFile);
    final placeholder = Container(
      width: size,
      height: size * 1.3,
      decoration: BoxDecoration(
        color: const Color(0xFF1C2730),
        borderRadius: BorderRadius.circular(6),
      ),
      child: const Icon(Icons.videogame_asset, color: Colors.white24),
    );
    if (url == null) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url,
        width: size,
        height: size * 1.3,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}

/// An arcade-style high score table for one board.
class ArcadeTable extends StatelessWidget {
  const ArcadeTable({
    super.key,
    required this.board,
    required this.names,
    required this.me,
  });

  final Board board;
  final Map<String, String> names;
  final String? me;

  static String ordinal(int n) {
    const s = ['ST', 'ND', 'RD'];
    return '$n${n <= 3 ? s[n - 1] : 'TH'}';
  }

  @override
  Widget build(BuildContext context) {
    final fmt = MaterialLocalizations.of(context);
    return Column(
      children: [
        for (var i = 0; i < board.entries.length; i++)
          Builder(
            builder: (context) {
              final e = board.entries[i];
              final mine = e.uid == me;
              final color = mine
                  ? neonBlue
                  : i == 0
                  ? const Color(0xFFFFD38A)
                  : Colors.white;
              final style = TextStyle(
                fontFamily: 'EightBitAtari',
                fontSize: 15,
                letterSpacing: 2,
                color: color,
                shadows: mine
                    ? [
                        Shadow(
                          color: neonBlue.withValues(alpha: 0.7),
                          blurRadius: 8,
                        ),
                      ]
                    : null,
              );
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(ordinal(i + 1), style: style),
                    ),
                    Expanded(
                      child: Text(
                        (names[e.uid] ?? '???').toUpperCase(),
                        style: style,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(fmt.formatDecimal(e.score), style: style),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// Shows a short message at the bottom of the screen.
void roomsSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// A room's name drawn in its chosen plate font and effect, from the room's
/// accent [color]. Every phone draws it itself; no image is shared.
class RoomNamePlate extends StatelessWidget {
  const RoomNamePlate({
    super.key,
    required this.name,
    required this.color,
    this.style = RoomStyle.standard,
    this.size = 22,
  });

  final String name;
  final Color color;
  final RoomStyle style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = style.safe;
    final family = plateFontFor(s.font).family;
    // Some plate fonts run wide or tall; keep them near the same footprint.
    final scale = switch (s.font) {
      'pressstart' || 'silkscreen' => 0.72,
      'monoton' || 'bungee' => 0.9,
      _ => 1.0,
    };
    TextStyle base(Color fill) => TextStyle(
          fontFamily: family,
          fontSize: size * scale,
          height: 1.25,
          color: fill,
        );
    final light = Color.lerp(color, Colors.white, 0.55)!;
    Widget text(TextStyle t) => Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t,
        );
    Widget shaded(List<Color> colors, List<double> stops) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
            stops: stops,
          ).createShader(r),
          child: text(base(Colors.white)),
        );
    final Widget plate = switch (s.effect) {
      'outline' => Stack(
          children: [
            text(base(Colors.white).copyWith(
              color: null,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * 0.14
                ..strokeJoin = StrokeJoin.round
                ..color = color,
            )),
            text(base(Colors.white)),
          ],
        ),
      'gradient' => shaded([Colors.white, light, color], const [0, 0.45, 1]),
      'glow' => text(base(light).copyWith(shadows: [
          Shadow(color: color, blurRadius: size * 0.5),
          Shadow(color: color.withValues(alpha: 0.8), blurRadius: size * 0.2),
        ])),
      'chrome' => Stack(
          children: [
            text(base(Colors.black).copyWith(shadows: [
              const Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2),
            ])),
            shaded(
              const [Color(0xFFFFFFFF), Color(0xFFB8C0C8), Color(0xFF5A626B),
                  Color(0xFFE8ECF0), Color(0xFF9AA3AD)],
              const [0, 0.45, 0.5, 0.75, 1],
            ),
          ],
        ),
      _ => text(base(Colors.white)),
    };
    return Semantics(label: name, excludeSemantics: true, child: plate);
  }
}
