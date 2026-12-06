import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum LogoArt { shipAndSaucer, joystick, cabinet, crt, kid, kidRight, kid2, kid3 }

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
    case LogoArt.kid2:
      // Side profile of a kid in a hoodie, hunched forward toward the screen
      // (and MODE), straight shaggy hair over the forehead, ear and nape,
      // holding a handheld joystick near the chest.
      final hair = Path()
        ..moveTo(50, 53)
        ..lineTo(45, 44)
        ..quadraticBezierTo(46, 14, 72, 11)
        ..quadraticBezierTo(98, 9, 104, 30)
        ..lineTo(108, 44)
        // choppy nape
        ..lineTo(103, 46)
        ..lineTo(106, 57)
        ..lineTo(99, 53)
        ..lineTo(100, 63)
        ..lineTo(93, 57)
        // over the ear
        ..lineTo(90, 66)
        ..lineTo(86, 56)
        ..lineTo(81, 63)
        ..lineTo(79, 53)
        // fringe strands back to the brow
        ..lineTo(72, 58)
        ..lineTo(70, 49)
        ..lineTo(63, 56)
        ..lineTo(62, 47)
        ..lineTo(56, 55)
        ..lineTo(55, 47)
        ..close();
      final face = Path()
        ..moveTo(50, 55)
        ..lineTo(47, 60)
        ..lineTo(41, 66)
        ..lineTo(47, 68)
        ..lineTo(45, 72)
        ..lineTo(48, 74)
        ..lineTo(47, 78)
        ..quadraticBezierTo(52, 84, 64, 83)
        ..lineTo(66, 92);
      final hoodie = Path()
        // hood bunched at the back of the neck, then the hunched back
        ..moveTo(98, 64)
        ..quadraticBezierTo(116, 62, 122, 72)
        ..cubicTo(162, 74, 198, 104, 200, 150)
        // sleeve: shoulder down to the elbow and forward to the hands
        ..moveTo(78, 92)
        ..quadraticBezierTo(108, 88, 118, 112)
        ..lineTo(124, 132)
        ..quadraticBezierTo(110, 142, 92, 134)
        ..lineTo(62, 122)
        ..moveTo(66, 92)
        ..quadraticBezierTo(72, 98, 70, 106)
        ..lineTo(64, 108)
        // hem
        ..moveTo(116, 150)
        ..lineTo(118, 140);
      final stick = Path()
        // handheld base, tilted toward the screen
        ..addRRect(RRect.fromLTRBR(22, 112, 64, 132, const Radius.circular(5)))
        ..moveTo(36, 112)
        ..lineTo(34, 94)
        ..addOval(Rect.fromCircle(center: const Offset(34, 87), radius: 7))
        // hands: one round the stick, one under the base
        ..addRRect(RRect.fromLTRBR(28, 97, 44, 110, const Radius.circular(5)))
        ..addRRect(RRect.fromLTRBR(56, 118, 70, 134, const Radius.circular(5)));
      final p = Path()
        ..addPath(hair, Offset.zero)
        ..addPath(face, Offset.zero)
        ..addPath(hoodie, Offset.zero)
        ..addPath(stick, Offset.zero);
      return (p, [(const Offset(50, 122), 4.0)], const []);
    case LogoArt.kid3:
      // Kid in a hoodie with straight shaggy hair, hunched toward the screen
      // (and MODE), holding a handheld joystick near the chest.
      final p = Path()
        ..moveTo(46.0, 58.0)
        ..quadraticBezierTo(40.0, 40.0, 52.0, 24.0)
        ..cubicTo(62.0, 8.0, 96.0, 6.0, 110.0, 22.0)
        ..quadraticBezierTo(118.0, 34.0, 114.0, 50.0)
        ..quadraticBezierTo(117.0, 58.0, 112.0, 67.0)
        ..quadraticBezierTo(110.0, 59.0, 106.0, 56.0)
        ..quadraticBezierTo(108.0, 66.0, 103.0, 73.0)
        ..quadraticBezierTo(101.0, 63.0, 99.0, 60.0)
        ..quadraticBezierTo(99.0, 70.0, 94.0, 75.0)
        ..quadraticBezierTo(92.0, 66.0, 91.0, 62.0)
        ..quadraticBezierTo(89.0, 70.0, 85.0, 73.0)
        ..quadraticBezierTo(85.0, 64.0, 83.0, 60.0)
        ..quadraticBezierTo(80.0, 67.0, 76.0, 69.0)
        ..quadraticBezierTo(75.0, 61.0, 73.0, 58.0)
        ..quadraticBezierTo(70.0, 66.0, 66.0, 68.0)
        ..quadraticBezierTo(65.0, 60.0, 63.0, 57.0)
        ..quadraticBezierTo(59.0, 64.0, 55.0, 65.0)
        ..quadraticBezierTo(55.0, 59.0, 53.0, 56.0)
        ..quadraticBezierTo(50.0, 62.0, 46.0, 58.0)
        ..close()
        ..moveTo(92.0, 14.0)
        ..quadraticBezierTo(72.0, 18.0, 62.0, 38.0)
        ..moveTo(102.0, 20.0)
        ..quadraticBezierTo(84.0, 28.0, 78.0, 48.0)
        ..moveTo(110.0, 34.0)
        ..quadraticBezierTo(98.0, 42.0, 95.0, 54.0)
        ..moveTo(50.0, 65.0)
        ..lineTo(47.0, 71.0)
        ..lineTo(42.0, 78.0)
        ..lineTo(37.0, 83.0)
        ..lineTo(44.0, 85.0)
        ..lineTo(42.0, 89.0)
        ..lineTo(46.0, 91.0)
        ..lineTo(43.0, 94.0)
        ..lineTo(46.0, 100.0)
        ..quadraticBezierTo(55.0, 108.0, 70.0, 104.0)
        ..lineTo(74.0, 111.0)
        ..moveTo(104.0, 76.0)
        ..quadraticBezierTo(122.0, 74.0, 130.0, 86.0)
        ..cubicTo(172.0, 86.0, 206.0, 112.0, 208.0, 152.0)
        ..moveTo(74.0, 111.0)
        ..quadraticBezierTo(82.0, 113.0, 84.0, 119.0)
        ..moveTo(92.0, 106.0)
        ..quadraticBezierTo(122.0, 104.0, 128.0, 128.0)
        ..lineTo(131.0, 141.0)
        ..quadraticBezierTo(116.0, 151.0, 96.0, 143.0)
        ..lineTo(82.0, 137.0)
        ..moveTo(126.0, 152.0)
        ..lineTo(128.0, 144.0)
        ..moveTo(20.0, 126.0)
        ..lineTo(70.0, 126.0)
        ..quadraticBezierTo(74.0, 126.0, 74.0, 130.0)
        ..lineTo(74.0, 144.0)
        ..quadraticBezierTo(74.0, 148.0, 70.0, 148.0)
        ..lineTo(20.0, 148.0)
        ..quadraticBezierTo(16.0, 148.0, 16.0, 144.0)
        ..lineTo(16.0, 130.0)
        ..quadraticBezierTo(16.0, 126.0, 20.0, 126.0)
        ..close()
        ..moveTo(33.0, 112.0)
        ..lineTo(33.0, 105.0)
        ..moveTo(40.0, 112.0)
        ..lineTo(40.0, 105.0)
        ..moveTo(30.0, 114.0)
        ..quadraticBezierTo(26.0, 114.0, 26.0, 118.0)
        ..lineTo(26.0, 124.0)
        ..quadraticBezierTo(26.0, 128.0, 30.0, 128.0)
        ..lineTo(44.0, 128.0)
        ..quadraticBezierTo(48.0, 128.0, 48.0, 124.0)
        ..lineTo(48.0, 118.0)
        ..quadraticBezierTo(48.0, 114.0, 44.0, 114.0)
        ..close()
        ..moveTo(30.0, 119.0)
        ..lineTo(44.0, 119.0)
        ..moveTo(30.0, 123.0)
        ..lineTo(44.0, 123.0)
        ..moveTo(66.0, 128.0)
        ..quadraticBezierTo(66.0, 122.0, 72.0, 122.0)
        ..quadraticBezierTo(82.0, 122.0, 82.0, 130.0)
        ..lineTo(82.0, 142.0)
        ..quadraticBezierTo(82.0, 150.0, 74.0, 150.0)
        ..quadraticBezierTo(66.0, 150.0, 66.0, 142.0)
        ..close()
        ..addOval(Rect.fromCircle(center: const Offset(36.5, 98), radius: 8));
      return (p, [(const Offset(58.0, 137.0), 4.0)], const []);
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
