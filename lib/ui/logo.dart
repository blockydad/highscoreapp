import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'alt_art.dart';

/// The "Attract Mode" wordmark: ATTRACT over MODE (left edges aligned), with
/// the electric-blue ship-and-saucer line art from the app icon in the open
/// space right of MODE. With [showSlogan], "Your scores, attractively logged." runs
/// underneath in the Atari 8-bit font, spanning exactly ATTRACT's width.
/// Drawn as vectors so it is sharp on any screen.
class AttractModeLogo extends StatelessWidget {
  const AttractModeLogo({
    super.key,
    this.color = Colors.white,
    this.showSlogan = false,
    this.sloganLines = defaultSloganLines,
    this.accentWords = const {},
    this.rightAlignLastLine = false,
  });

  final Color color;
  final bool showSlogan;

  /// The slogan, word by word, one list per line. Lines are left-aligned
  /// under ATTRACT and sized so the longest spans ATTRACT's width.
  final List<List<String>> sloganLines;

  /// Slogan words drawn in the logo's electric blue.
  final Set<String> accentWords;

  /// Ends the last slogan line at ATTRACT's right edge instead of its left.
  final bool rightAlignLastLine;

  static const List<List<String>> defaultSloganLines = [
    ['Your', 'scores,', 'attractively'],
    ['logged.'],
  ];

  static const String name = 'Attract Mode';
  static const String slogan = 'Your scores, attractively logged.';

  /// The line art's electric blue, also used to accent the slogan.
  static const Color electricBlue = _LogoPainter.electricBlue;

  @override
  Widget build(BuildContext context) {
    final painter = _LogoPainter(
      color: color,
      showSlogan: showSlogan,
      lines: sloganLines,
      accent: accentWords,
      rightAlignLast: rightAlignLastLine,
    );
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: FittedBox(
        child: CustomPaint(size: painter.measure(), painter: painter),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter({
    required this.color,
    required this.showSlogan,
    required this.lines,
    required this.accent,
    this.rightAlignLast = false,
  });

  final Color color;
  final bool showSlogan;
  final List<List<String>> lines;
  final Set<String> accent;
  final bool rightAlignLast;

  static const double em = 100;
  static const Color electricBlue = Color(0xFF7FE3FF);

  // Righteous ink extents at font size 100 (kerning applied), measured from
  // the bundled font.
  static const double _attractInkLeft = 5.712890625;
  static const double _attractInkRight = 434.375;
  static const double _modeInkLeft = 6.005859375;
  static const double _modeInkRight = 279.638671875;

  /// How much the two lines overlap vertically (tight, like box-art titles).
  static const double _lineOverlap = 0.16;

  /// Righteous cap height as a fraction of the font size (1434 / 2048 units).
  static const double _capHeight = 0.70;

  /// The slogan's caps start this far below MODE's baseline: the same gap
  /// as from ATTRACT's baseline to MODE's cap top.
  static const double _sloganGap = 14;

  // Line art geometry (design units): the ship sits at [_shipPos], turned
  // [_shipTurn] clockwise; the saucer is [_shotRange] from the ship's nose,
  // along a line [_shotAngle] above horizontal.
  static const Offset _shipPos = Offset(62, 150);
  static const double _shipTurn = 64 * math.pi / 180;
  static const double _shotAngle = 26 * math.pi / 180;
  static const double _shotRange = 143;
  static const double _shipNose = 78 * 0.62;

  late final TextPainter _attract = _text('ATTRACT');
  late final TextPainter _mode = _text('MODE');

  TextPainter _text(String s) => TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(
        fontFamily: 'Righteous',
        fontSize: em,
        color: color,
        height: 1.0,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  double get _baseline =>
      _attract.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  double get _modeTop => _attract.height * (1 - _lineOverlap);
  double get _width => math.max(_attract.width, _mode.width);

  // EightBit Atari is an 8x8 monospace pixel font (1 em = 8 pixels). Words
  // are set with half-em gaps; the Y's ink starts 1 pixel in, the final
  // period leaves 3 pixels after it, and caps start 1 pixel below the top
  // of a height-1.0 line box.
  static const double _lineStepEm = 1.4;
  static const double _wordGapEm = 0.5;
  static const double _firstInkEm = 0.125;
  static const double _lastTrailEm = 0.375;
  static const double _capTopEm = 0.125;

  double _spanEm(List<String> words) {
    final chars = words.fold<int>(0, (n, w) => n + w.length);
    return chars + _wordGapEm * (words.length - 1) - _firstInkEm - _lastTrailEm;
  }

  double get _sloganSize =>
      (_attractInkRight - _attractInkLeft) /
      lines.map(_spanEm).reduce(math.max);

  double get _sloganTop =>
      _modeTop + _baseline + _sloganGap - _capTopEm * _sloganSize;

  Size measure() => showSlogan
      ? Size(
          _width,
          _sloganTop + _sloganSize * (1 + _lineStepEm * (lines.length - 1)),
        )
      : Size(_width, _modeTop + _mode.height);

  @override
  void paint(Canvas canvas, Size size) {
    _attract.paint(canvas, Offset.zero);
    final modeLeft = _attractInkLeft - _modeInkLeft;
    _mode.paint(canvas, Offset(modeLeft, _modeTop));

    // Line art fills the space right of MODE, from the top of its letters
    // to its baseline, centred between MODE and ATTRACT's right edge.
    final capTop = _modeTop + _baseline - em * _capHeight;
    _paintArt(
      canvas,
      Rect.fromLTRB(
        modeLeft + _modeInkRight,
        capTop,
        _attractInkRight,
        _modeTop + _baseline,
      ),
    );

    if (showSlogan) _paintSlogan(canvas);
  }

  void _paintSlogan(Canvas canvas) {
    final f = _sloganSize;
    TextStyle style(Color c) => TextStyle(
      fontFamily: 'EightBitAtari',
      fontSize: f,
      height: 1.0,
      color: c.withValues(alpha: 0.95),
      shadows: [
        Shadow(color: const Color(0xCC000000), offset: Offset(0, f * 0.11)),
      ],
    );
    var y = _sloganTop;
    for (final line in lines) {
      var x = _attractInkLeft - _firstInkEm * f;
      if (rightAlignLast && identical(line, lines.last) && lines.length > 1) {
        x =
            _attractInkRight +
            _lastTrailEm * f -
            (_spanEm(line) + _firstInkEm + _lastTrailEm) * f;
      }
      for (final w in line) {
        final p = TextPainter(
          text: TextSpan(
            text: w,
            style: style(accent.contains(w) ? electricBlue : color),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        p.paint(canvas, Offset(x, y));
        x += p.width + _wordGapEm * f;
      }
      y += f * _lineStepEm;
    }
  }

  /// Ship lower-left firing three shots at the saucer upper-right, scaled to
  /// fit [r]'s height, top-aligned and centred across it.
  void _paintArt(Canvas canvas, Rect r) {
    if (debugLogoArt != LogoArt.shipAndSaucer) {
      paintAltArt(canvas, r, debugLogoArt);
      return;
    }
    const rot = _shipTurn;
    final nose =
        _shipPos +
        Offset(_shipNose * math.sin(rot), -_shipNose * math.cos(rot));
    final saucerPos =
        nose +
        Offset(
          _shotRange * math.cos(_shotAngle),
          -_shotRange * math.sin(_shotAngle),
        );
    const shipPos = _shipPos;

    // The saucer is a single outline (dome, rim and hull, with no lines
    // across its body) and the ship a plain triangle: our own shapes.
    final saucer = Path()
      ..addPolygon(const [
        Offset(-22, -50),
        Offset(22, -50),
        Offset(34, -26),
        Offset(92, 4),
        Offset(50, 34),
        Offset(-50, 34),
        Offset(-92, 4),
        Offset(-34, -26),
      ], true);
    final ship = Path()
      ..addPolygon(const [
        Offset(0, -78),
        Offset(46, 58),
        Offset(-46, 58),
      ], true);

    final lines = Path()
      ..addPath(
        saucer,
        Offset.zero,
        matrix4:
            (Matrix4.identity()
                  ..translateByDouble(saucerPos.dx, saucerPos.dy, 0, 1)
                  ..scaleByDouble(0.62, 0.62, 1, 1))
                .storage,
      )
      ..addPath(
        ship,
        Offset.zero,
        matrix4:
            (Matrix4.identity()
                  ..translateByDouble(shipPos.dx, shipPos.dy, 0, 1)
                  ..rotateZ(rot)
                  ..scaleByDouble(0.62, 0.62, 1, 1))
                .storage,
      );
    final shots = [
      for (final t in [0.03, 0.27, 0.51]) Offset.lerp(nose, saucerPos, t)!,
    ];
    var content = lines.getBounds();
    for (final c in shots) {
      content = content.expandToInclude(Rect.fromCircle(center: c, radius: 5));
    }
    content = content.inflate(2.5);
    final s = math.min(r.width / content.width, r.height / content.height);
    canvas.save();
    canvas.translate(r.center.dx - content.width * s / 2, r.top);
    canvas.scale(s);
    canvas.translate(-content.left, -content.top);

    Paint stroke(double blur, double opacity) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = electricBlue.withValues(alpha: opacity)
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    Paint dot(double blur, double opacity) => Paint()
      ..color = electricBlue.withValues(alpha: opacity)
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
  bool shouldRepaint(_LogoPainter old) =>
      old.color != color ||
      old.showSlogan != showSlogan ||
      old.lines != lines ||
      old.accent != accent ||
      old.rightAlignLast != rightAlignLast;
}
