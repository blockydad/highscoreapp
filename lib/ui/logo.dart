import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The "Game Journal" wordmark: GAME right-aligned over JOURNAL, with the
/// electric-blue ship-and-saucer line art from the app icon in the open space
/// above "JOU". Drawn as vectors so it is sharp on any screen.
class GameJournalLogo extends StatelessWidget {
  const GameJournalLogo({super.key, this.color = Colors.white});

  final Color color;

  static const double _fontSize = 100;

  @override
  Widget build(BuildContext context) {
    final painter = _LogoPainter(color: color);
    return Semantics(
      label: 'Game Journal',
      child: FittedBox(
        child: CustomPaint(size: painter.measure(), painter: painter),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.color})
      : _game = _text('GAME', color),
        _journal = _text('JOURNAL', color);

  final Color color;
  final TextPainter _game;
  final TextPainter _journal;

  static const Color electricBlue = Color(0xFF7FE3FF);
  static const Color shotBlue = Color(0xFFBFF3FF);

  /// How much the two lines overlap vertically (tight, like box-art titles).
  static const double _lineOverlap = 0.16;

  /// GAME sits this far (in ems) in from JOURNAL's right edge.
  static const double _gameInset = 0.32;

  /// Righteous cap height as a fraction of the font size (1434 / 2048 units).
  static const double _capHeight = 0.70;

  static TextPainter _text(String s, Color color) => TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontFamily: 'Righteous',
            fontSize: GameJournalLogo._fontSize,
            color: color,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  double get _journalTop => _game.height * (1 - _lineOverlap);

  Size measure() => Size(
        math.max(_journal.width, _game.width),
        _journalTop + _journal.height,
      );

  @override
  void paint(Canvas canvas, Size size) {
    const em = GameJournalLogo._fontSize;
    final width = measure().width;
    final gameLeft = width - _game.width - em * _gameInset;
    _game.paint(canvas, Offset(gameLeft, 0));
    _journal.paint(canvas, Offset(0, _journalTop));

    // Line art fills the gap left of GAME, above JOU, within GAME's letter
    // height: the saucer's top is level with the top of the letters.
    final baseline =
        _game.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final capTop = baseline - em * _capHeight;
    final gap = gameLeft - em * 0.08;
    if (gap <= 0) return;
    final art = Rect.fromLTRB(em * 0.02, capTop, gap, baseline);
    _paintArt(canvas, art);
  }

  /// Ship lower-left firing three shots at the saucer upper-right. Designed
  /// in a 300x200 box and scaled into [r].
  void _paintArt(Canvas canvas, Rect r) {
    // Tight bounds of the drawing (incl. stroke) in the 300x200 design box.
    const content = Rect.fromLTRB(26, 16, 285, 196);
    final s = math.min(r.width / content.width, r.height / content.height);
    canvas.save();
    // Top-right aligned: the art hugs GAME, and the top of the saucer is
    // level with the top of GAME's letters.
    canvas.translate(r.right - content.width * s, r.top);
    canvas.scale(s);
    canvas.translate(-content.left, -content.top);

    final saucer = Path()
      ..addPolygon(const [Offset(-34, -26), Offset(-22, -50), Offset(22, -50), Offset(34, -26)], true)
      ..addPolygon(const [Offset(-92, 4), Offset(-34, -26), Offset(34, -26), Offset(92, 4)], true)
      ..addPolygon(const [Offset(-92, 4), Offset(-50, 34), Offset(50, 34), Offset(92, 4)], false);
    final ship = Path()
      ..addPolygon(const [
        Offset(0, -78),
        Offset(46, 58),
        Offset(18, 40),
        Offset(-18, 40),
        Offset(-46, 58),
      ], true);

    final lines = Path()
      ..addPath(
        saucer,
        Offset.zero,
        matrix4: (Matrix4.identity()
              ..translateByDouble(225, 50, 0, 1)
              ..scaleByDouble(0.62, 0.62, 1, 1))
            .storage,
      )
      ..addPath(
        ship,
        Offset.zero,
        matrix4: (Matrix4.identity()
              ..translateByDouble(62, 150, 0, 1)
              ..rotateZ(56 * math.pi / 180)
              ..scaleByDouble(0.62, 0.62, 1, 1))
            .storage,
      );
    const shots = [Offset(105, 122), Offset(135, 102), Offset(165, 82)];

    Paint stroke(double blur, double opacity) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = electricBlue.withValues(alpha: opacity)
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    Paint dot(double blur, double opacity) => Paint()
      ..color = shotBlue.withValues(alpha: opacity)
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

    for (final (blur, opacity) in [(8.0, 0.7), (3.0, 0.8), (0.0, 1.0)]) {
      canvas.drawPath(lines, stroke(blur, opacity));
      for (final c in shots) {
        canvas.drawCircle(c, 5, dot(blur, opacity));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.color != color;
}
