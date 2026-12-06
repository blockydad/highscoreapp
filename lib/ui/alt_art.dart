import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum LogoArt { shipAndSaucer, joystick, cabinet, crt, kid, kidRight }

LogoArt debugLogoArt = LogoArt.shipAndSaucer;

const _blue = Color(0xFF7FE3FF);

Path _rrect(double l, double t, double r, double b, double rad) =>
    Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(rad)));

/// Line art plus dots (filled) and optional text, in its own coordinates.
(Path, List<(Offset, double)>, List<(String, Offset, double)>) artFor(LogoArt a) {
  switch (a) {
    case LogoArt.joystick:
      // Base lower left, shaft leaning up and right to the ball top, two
      // fire buttons on the base: the diagonal mirrors ship-to-saucer.
      final p = Path()
        ..addPath(_rrect(0, 112, 150, 150, 12), Offset.zero)
        ..moveTo(52, 112)
        ..lineTo(152, 36)
        ..addOval(Rect.fromCircle(center: const Offset(170, 22), radius: 22))
        ..addOval(Rect.fromCenter(center: const Offset(52, 112), width: 44, height: 12));
      return (
        p,
        [(const Offset(104, 131), 8.0), (const Offset(130, 131), 8.0)],
        const [],
      );
    case LogoArt.cabinet:
      // A cabinet lower left; a coin flies up and right toward it... from it.
      final p = Path()
        // cabinet outline: marquee, screen bezel slope, control panel, base
        ..moveTo(10, 0)
        ..lineTo(80, 0)
        ..lineTo(80, 150)
        ..lineTo(10, 150)
        ..lineTo(10, 96)
        ..lineTo(0, 84)
        ..lineTo(0, 76)
        ..lineTo(10, 70)
        ..close()
        ..moveTo(10, 20)
        ..lineTo(80, 20)
        ..addRRect(RRect.fromLTRBR(20, 30, 70, 66, const Radius.circular(5)))
        ..addRect(const Rect.fromLTRB(36, 112, 54, 130))
        // the coin, upper right
        ..addOval(Rect.fromCircle(center: const Offset(196, 24), radius: 22))
        ..addOval(Rect.fromCircle(center: const Offset(196, 24), radius: 12));
      final dots = [
        for (final t in [0.25, 0.48, 0.71])
          (Offset.lerp(const Offset(80, 96), const Offset(174, 34), t)!, 5.0),
      ];
      return (p, dots, const []);
    case LogoArt.crt:
      // A little CRT set lower left with its rabbit ears reaching up and
      // right; the screen reads HI.
      final p = Path()
        ..addPath(_rrect(0, 58, 150, 150, 14), Offset.zero)
        ..addPath(_rrect(12, 70, 116, 138, 10), Offset.zero)
        ..addOval(Rect.fromCircle(center: const Offset(133, 86), radius: 7))
        ..addOval(Rect.fromCircle(center: const Offset(133, 114), radius: 7))
        ..moveTo(75, 58)
        ..lineTo(118, 14)
        ..moveTo(75, 58)
        ..lineTo(176, 22);
      return (
        p,
        [(const Offset(118, 14), 6.0), (const Offset(176, 22), 6.0)],
        const [('HI', Offset(64, 104), 30.0)],
      );
    case LogoArt.kid:
    case LogoArt.kidRight:
      // A shaggy-haired kid in profile, hunched forward over a joystick.
      // Drawn upright facing right, then sheared so the kid leans in; for
      // [LogoArt.kid] mirrored so the kid faces MODE, with the joystick lower
      // left and the head upper right, like the ship and saucer.
      const centre = Offset(68, 48);
      const hair = [
        Offset(40, 82), Offset(29, 70), Offset(28, 56), Offset(27, 42),
        Offset(35, 28), Offset(47, 18), Offset(62, 12), Offset(78, 12),
        Offset(92, 18), Offset(102, 28), Offset(105, 40), Offset(99, 47),
      ];
      final body = Path()
        ..moveTo(10, 150)
        ..cubicTo(8, 124, 14, 104, 30, 96)
        ..lineTo(44, 86)
        ..lineTo(hair.first.dx, hair.first.dy);
      for (var k = 1; k < hair.length; k++) {
        final a = hair[k - 1], b = hair[k];
        final mid = (a + b) / 2;
        final out = mid - centre;
        final c = mid + out / out.distance * 9;
        body.quadraticBezierTo(c.dx, c.dy, b.dx, b.dy);
      }
      body
        // face: nose, lips, chin
        ..lineTo(103, 50)
        ..lineTo(111, 58)
        ..lineTo(104, 62)
        ..lineTo(106, 67)
        ..lineTo(103, 70)
        ..lineTo(104, 76)
        ..quadraticBezierTo(97, 83, 90, 83)
        // neck and chest
        ..lineTo(90, 93)
        ..cubicTo(100, 102, 104, 118, 102, 150);
      final figure = Path()
        ..addPath(body, Offset.zero)
        // arm reaching forward and down to the stick
        ..moveTo(62, 104)
        ..lineTo(98, 130)
        ..lineTo(134, 110);
      // Lean: shift each point forward by 0.3 x its height above the floor.
      final lean = Matrix4.identity()
        ..setEntry(0, 1, -0.3)
        ..setEntry(0, 3, 45);
      final p = Path()
        ..addPath(figure.transform(lean.storage), Offset.zero)
        // joystick: base, shaft, ball top in the kid's hand
        ..addRRect(RRect.fromLTRBR(124, 130, 198, 148, const Radius.circular(6)))
        ..moveTo(156, 130)
        ..lineTo(153, 112)
        ..addOval(Rect.fromCircle(center: const Offset(152, 104), radius: 9));
      final dots = [(const Offset(182, 139), 5.0)];
      if (a == LogoArt.kidRight) return (p, dots, const []);
      final m = Matrix4.identity()
        ..translateByDouble(210, 0, 0, 1)
        ..scaleByDouble(-1, 1, 1, 1);
      return (
        p.transform(m.storage),
        [for (final (c, r) in dots) (Offset(210 - c.dx, c.dy), r)],
        const [],
      );
    case LogoArt.shipAndSaucer:
      throw StateError('drawn by the logo painter');
  }
}

/// Fits [a] to [r] (height-first, top-aligned, centred across) and paints it
/// with the logo's three-pass glow.
void paintAltArt(Canvas canvas, Rect r, LogoArt a, {bool centreY = false}) {
  final (lines, dots, texts) = artFor(a);
  var content = lines.getBounds();
  for (final (c, rad) in dots) {
    content = content.expandToInclude(Rect.fromCircle(center: c, radius: rad));
  }
  content = content.inflate(2.5);
  final s = math.min(r.width / content.width, r.height / content.height);
  canvas.save();
  canvas.translate(
    r.center.dx - content.width * s / 2,
    centreY ? r.center.dy - content.height * s / 2 : r.top,
  );
  canvas.scale(s);
  canvas.translate(-content.left, -content.top);
  for (final (blur, opacity) in [(8.0, 0.7), (3.0, 0.8), (0.0, 1.0)]) {
    final mf = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    canvas.drawPath(
      lines,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = _blue.withValues(alpha: opacity)
        ..maskFilter = mf,
    );
    for (final (c, rad) in dots) {
      canvas.drawCircle(c, rad, Paint()..color = _blue.withValues(alpha: opacity)..maskFilter = mf);
    }
    for (final (t, c, size) in texts) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontFamily: 'EightBitAtari',
            fontSize: size,
            height: 1,
            foreground: Paint()
              ..color = _blue.withValues(alpha: opacity)
              ..maskFilter = mf,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
  }
  canvas.restore();
}
