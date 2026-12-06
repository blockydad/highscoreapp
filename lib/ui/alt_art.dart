import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

enum LogoArt { shipAndSaucer, joystick, cabinet, crt, kid, kidRight, kid2, kid3, kid4, kid5, fireStick, fireStick2, fireStick3, fireStick4 }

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
    case LogoArt.kid4:
      // Simplified outline after Josh's reference: shaggy-haired kid in a
      // hoodie, hunched forward on a low couch seat with a corded joystick.
      final p = Path()
        ..moveTo(211.1, 63.4)
        ..quadraticBezierTo(203.8, 57.7, 202.8, 49.4)
        ..quadraticBezierTo(201.8, 43.7, 204.4, 39.0)
        ..lineTo(201.8, 36.4)
        ..quadraticBezierTo(208.0, 25.0, 220.0, 20.3)
        ..quadraticBezierTo(231.4, 15.6, 244.4, 15.6)
        ..lineTo(250.1, 11.4)
        ..lineTo(251.2, 15.6)
        ..quadraticBezierTo(269.4, 17.2, 278.2, 29.1)
        ..lineTo(284.4, 31.2)
        ..lineTo(280.8, 35.9)
        ..quadraticBezierTo(284.4, 44.2, 281.8, 51.5)
        ..lineTo(285.5, 55.6)
        ..lineTo(277.2, 57.7)
        ..quadraticBezierTo(273.0, 67.6, 265.2, 72.8)
        ..lineTo(260.0, 81.1)
        ..quadraticBezierTo(257.4, 75.4, 254.3, 72.8)
        ..quadraticBezierTo(251.2, 75.4, 246.5, 75.9)
        ..quadraticBezierTo(247.0, 70.2, 242.3, 66.6)
        ..quadraticBezierTo(239.7, 68.6, 234.5, 69.2)
        ..quadraticBezierTo(235.0, 64.0, 230.9, 61.4)
        ..quadraticBezierTo(227.8, 64.5, 222.6, 65.0)
        ..quadraticBezierTo(223.1, 60.3, 220.0, 58.2)
        ..quadraticBezierTo(217.4, 62.4, 211.1, 63.4)
        ..close()
        ..moveTo(241.8, 19.8)
        ..quadraticBezierTo(228.3, 28.6, 223.1, 46.8)
        ..moveTo(263.1, 23.9)
        ..quadraticBezierTo(250.6, 35.4, 249.1, 55.6)
        ..moveTo(211.1, 62.9)
        ..quadraticBezierTo(209.0, 67.1, 208.0, 70.2)
        ..quadraticBezierTo(205.9, 73.8, 207.0, 75.9)
        ..quadraticBezierTo(209.0, 77.5, 210.6, 77.5)
        ..quadraticBezierTo(210.6, 79.6, 212.7, 80.6)
        ..quadraticBezierTo(213.7, 82.2, 215.8, 82.7)
        ..lineTo(213.2, 83.7)
        ..quadraticBezierTo(213.2, 86.3, 215.8, 87.9)
        ..quadraticBezierTo(216.8, 94.1, 221.5, 97.2)
        ..quadraticBezierTo(231.4, 99.8, 242.8, 94.1)
        ..quadraticBezierTo(248.6, 91.5, 254.3, 88.4)
        ..moveTo(213.2, 62.4)
        ..quadraticBezierTo(215.8, 61.4, 218.4, 62.9)
        ..moveTo(273.0, 57.7)
        ..quadraticBezierTo(283.4, 49.4, 295.9, 50.4)
        ..quadraticBezierTo(299.5, 55.6, 299.0, 60.8)
        ..quadraticBezierTo(311.0, 64.5, 316.2, 73.8)
        ..quadraticBezierTo(318.8, 78.0, 317.7, 80.6)
        ..quadraticBezierTo(340.6, 93.6, 364.0, 111.8)
        ..quadraticBezierTo(384.8, 130.0, 390.0, 158.6)
        ..quadraticBezierTo(390.0, 166.4, 386.9, 169.5)
        ..moveTo(257.4, 79.0)
        ..quadraticBezierTo(253.8, 83.2, 254.3, 88.4)
        ..quadraticBezierTo(251.2, 104.0, 254.8, 119.6)
        ..quadraticBezierTo(258.4, 135.2, 267.8, 145.6)
        ..moveTo(299.0, 93.6)
        ..quadraticBezierTo(317.2, 114.4, 321.4, 140.4)
        ..quadraticBezierTo(322.4, 153.4, 314.6, 155.0)
        ..quadraticBezierTo(288.6, 148.2, 270.4, 152.9)
        ..quadraticBezierTo(257.4, 158.6, 249.1, 163.3)
        ..moveTo(249.1, 163.3)
        ..lineTo(260.0, 186.2)
        ..quadraticBezierTo(270.4, 179.4, 291.2, 171.6)
        ..quadraticBezierTo(304.2, 166.4, 314.6, 155.0)
        ..moveTo(249.1, 163.3)
        ..quadraticBezierTo(242.8, 156.0, 237.6, 149.2)
        ..quadraticBezierTo(235.0, 145.6, 229.8, 145.6)
        ..lineTo(220.0, 146.1)
        ..quadraticBezierTo(214.8, 147.2, 214.8, 153.4)
        ..lineTo(215.3, 161.2)
        ..quadraticBezierTo(216.3, 166.9, 222.6, 167.4)
        ..lineTo(251.2, 168.0)
        ..moveTo(220.0, 146.1)
        ..quadraticBezierTo(217.4, 141.4, 221.5, 139.4)
        ..quadraticBezierTo(225.7, 137.8, 227.8, 142.0)
        ..quadraticBezierTo(228.3, 144.6, 226.2, 145.6)
        ..moveTo(260.0, 186.2)
        ..quadraticBezierTo(249.6, 194.5, 237.1, 192.4)
        ..quadraticBezierTo(234.0, 191.4, 235.0, 187.7)
        ..moveTo(224.6, 168.0)
        ..lineTo(225.2, 175.2)
        ..moveTo(214.8, 174.7)
        ..lineTo(234.5, 175.2)
        ..quadraticBezierTo(237.1, 175.2, 236.6, 178.4)
        ..lineTo(235.6, 187.7)
        ..quadraticBezierTo(235.0, 190.8, 231.9, 190.8)
        ..lineTo(215.3, 190.3)
        ..quadraticBezierTo(212.2, 190.3, 212.2, 187.2)
        ..lineTo(212.7, 177.8)
        ..quadraticBezierTo(212.7, 174.7, 214.8, 174.7)
        ..close()
        ..moveTo(212.2, 186.2)
        ..quadraticBezierTo(205.4, 188.8, 199.7, 196.6)
        ..quadraticBezierTo(193.4, 208.0, 192.4, 221.0)
        ..quadraticBezierTo(190.8, 239.2, 176.8, 249.6)
        ..quadraticBezierTo(166.4, 254.3, 156.0, 257.4)
        ..moveTo(319.8, 159.1)
        ..quadraticBezierTo(291.2, 169.0, 270.4, 181.0)
        ..quadraticBezierTo(260.0, 188.2, 261.6, 200.2)
        ..quadraticBezierTo(262.6, 208.0, 263.1, 257.4)
        ..moveTo(335.4, 205.4)
        ..quadraticBezierTo(322.4, 203.3, 314.6, 205.4)
        ..quadraticBezierTo(309.9, 209.6, 309.9, 218.4)
        ..lineTo(310.4, 257.4)
        ..moveTo(263.1, 257.4)
        ..quadraticBezierTo(286.0, 259.0, 310.4, 257.4)
        ..moveTo(242.3, 194.0)
        ..lineTo(241.8, 249.6)
        ..quadraticBezierTo(228.8, 251.2, 224.1, 255.8)
        ..quadraticBezierTo(223.6, 258.4, 228.8, 258.4)
        ..lineTo(260.0, 258.4)
        ..moveTo(387.4, 169.5)
        ..quadraticBezierTo(405.6, 156.0, 429.0, 156.0)
        ..quadraticBezierTo(447.2, 158.6, 455.0, 166.4)
        ..moveTo(335.4, 205.4)
        ..quadraticBezierTo(330.2, 192.4, 343.2, 188.8)
        ..quadraticBezierTo(390.0, 182.0, 447.2, 184.6)
        ..quadraticBezierTo(462.8, 186.2, 463.8, 197.6)
        ..quadraticBezierTo(465.4, 215.8, 460.2, 228.8)
        ..quadraticBezierTo(442.0, 234.0, 405.6, 228.8)
        ..quadraticBezierTo(364.0, 221.0, 335.4, 205.4)
        ..close()
        ..moveTo(338.0, 208.0)
        ..lineTo(338.0, 257.4)
        ..lineTo(494.0, 257.4)
        ..moveTo(411.8, 158.6)
        ..quadraticBezierTo(408.2, 135.2, 405.6, 115.4)
        ..lineTo(369.2, 116.0)
        ..moveTo(405.6, 115.4)
        ..quadraticBezierTo(410.8, 85.8, 417.6, 78.0)
        ..quadraticBezierTo(426.4, 75.4, 488.8, 75.4)
        ..quadraticBezierTo(496.6, 77.0, 497.1, 85.8)
        ..lineTo(497.1, 114.4)
        ..moveTo(457.6, 183.0)
        ..lineTo(457.6, 135.2)
        ..quadraticBezierTo(460.2, 118.6, 475.8, 116.0)
        ..quadraticBezierTo(491.4, 113.9, 504.4, 114.9)
        ..quadraticBezierTo(510.1, 116.5, 510.1, 124.8)
        ..lineTo(510.1, 257.4)
        ..lineTo(494.0, 257.4)
        ..moveTo(475.8, 116.0)
        ..quadraticBezierTo(491.4, 117.0, 493.5, 140.4)
        ..lineTo(494.0, 257.4);
      return (p, const [], const []);
    case LogoArt.kid5:
      // Flat side-view profile, v4: shaggy-haired kid in a hoodie on a
      // low couch, holding a corded joystick. Fewer lines, no depth.
      final p = Path()
        ..moveTo(211.1, 63.4)
        ..quadraticBezierTo(203.8, 57.7, 202.8, 49.4)
        ..quadraticBezierTo(201.8, 43.7, 204.4, 39.0)
        ..lineTo(201.8, 36.4)
        ..quadraticBezierTo(208.0, 25.0, 220.0, 20.3)
        ..quadraticBezierTo(231.4, 15.6, 244.4, 15.6)
        ..lineTo(250.1, 11.4)
        ..lineTo(251.2, 15.6)
        ..quadraticBezierTo(269.4, 17.2, 278.2, 29.1)
        ..lineTo(284.4, 31.2)
        ..lineTo(280.8, 35.9)
        ..quadraticBezierTo(284.4, 44.2, 281.8, 51.5)
        ..quadraticBezierTo(280.3, 55.6, 277.2, 57.7)
        ..quadraticBezierTo(273.0, 67.6, 265.2, 72.8)
        ..lineTo(260.0, 81.1)
        ..quadraticBezierTo(257.4, 75.4, 254.3, 72.8)
        ..quadraticBezierTo(251.2, 75.4, 246.5, 75.9)
        ..quadraticBezierTo(247.0, 70.2, 242.3, 66.6)
        ..quadraticBezierTo(239.7, 68.6, 234.5, 69.2)
        ..quadraticBezierTo(235.0, 64.0, 230.9, 61.4)
        ..quadraticBezierTo(227.8, 64.5, 222.6, 65.0)
        ..quadraticBezierTo(223.1, 60.3, 220.0, 58.2)
        ..quadraticBezierTo(217.4, 62.4, 211.1, 63.4)
        ..close()
        ..moveTo(211.1, 63.4)
        ..quadraticBezierTo(209.0, 67.1, 208.0, 70.2)
        ..quadraticBezierTo(205.9, 73.8, 207.0, 75.9)
        ..quadraticBezierTo(209.0, 77.5, 210.6, 77.5)
        ..quadraticBezierTo(210.6, 79.6, 212.7, 80.6)
        ..quadraticBezierTo(213.7, 82.2, 215.8, 82.7)
        ..lineTo(213.2, 83.7)
        ..quadraticBezierTo(213.2, 86.3, 215.8, 87.9)
        ..quadraticBezierTo(216.8, 94.1, 221.5, 97.2)
        ..quadraticBezierTo(231.4, 99.8, 242.8, 94.1)
        ..quadraticBezierTo(248.6, 91.5, 254.3, 88.4)
        ..moveTo(213.2, 65.5)
        ..quadraticBezierTo(215.8, 64.0, 218.4, 66.0)
        ..quadraticBezierTo(215.8, 67.1, 213.2, 65.5)
        ..close()
        ..moveTo(277.2, 57.7)
        ..quadraticBezierTo(286.0, 51.0, 295.9, 50.4)
        ..quadraticBezierTo(299.5, 55.6, 299.0, 60.8)
        ..quadraticBezierTo(311.0, 64.5, 316.2, 73.8)
        ..quadraticBezierTo(318.8, 78.0, 317.7, 80.6)
        ..quadraticBezierTo(340.6, 93.6, 364.0, 111.8)
        ..quadraticBezierTo(384.8, 130.0, 390.0, 161.2)
        ..quadraticBezierTo(391.0, 174.2, 386.9, 179.4)
        ..moveTo(260.0, 81.1)
        ..quadraticBezierTo(253.8, 83.2, 254.3, 88.4)
        ..quadraticBezierTo(251.2, 104.0, 254.8, 122.2)
        ..quadraticBezierTo(259.0, 140.4, 270.4, 153.4)
        ..moveTo(249.1, 163.3)
        ..lineTo(270.4, 153.4)
        ..quadraticBezierTo(293.8, 146.1, 317.2, 150.8)
        ..quadraticBezierTo(324.0, 155.0, 318.8, 159.1)
        ..quadraticBezierTo(291.2, 169.0, 260.0, 186.2)
        ..close()
        ..moveTo(318.8, 159.1)
        ..quadraticBezierTo(358.8, 166.4, 386.9, 179.4)
        ..moveTo(249.1, 163.3)
        ..quadraticBezierTo(241.8, 155.0, 234.0, 153.9)
        ..lineTo(223.1, 155.0)
        ..quadraticBezierTo(216.8, 156.0, 216.8, 162.2)
        ..lineTo(217.4, 168.5)
        ..quadraticBezierTo(218.4, 173.7, 224.1, 173.7)
        ..lineTo(254.0, 173.7)
        ..moveTo(225.7, 154.4)
        ..lineTo(225.7, 152.4)
        ..moveTo(225.7, 152.4)
        ..quadraticBezierTo(220.5, 152.4, 220.5, 147.2)
        ..quadraticBezierTo(220.5, 142.0, 225.7, 142.0)
        ..quadraticBezierTo(230.9, 142.0, 230.9, 147.2)
        ..quadraticBezierTo(230.9, 152.4, 225.7, 152.4)
        ..moveTo(225.2, 173.7)
        ..lineTo(225.2, 179.4)
        ..moveTo(217.4, 179.4)
        ..lineTo(233.5, 179.4)
        ..quadraticBezierTo(236.6, 179.4, 236.6, 182.5)
        ..lineTo(236.6, 189.3)
        ..quadraticBezierTo(236.6, 192.4, 233.5, 192.4)
        ..lineTo(217.4, 192.4)
        ..quadraticBezierTo(214.2, 192.4, 214.2, 189.3)
        ..lineTo(214.2, 182.5)
        ..quadraticBezierTo(214.2, 179.4, 217.4, 179.4)
        ..close()
        ..moveTo(214.2, 187.7)
        ..quadraticBezierTo(205.4, 190.8, 200.2, 200.2)
        ..quadraticBezierTo(194.5, 213.2, 193.4, 226.2)
        ..quadraticBezierTo(191.4, 244.4, 176.8, 252.2)
        ..quadraticBezierTo(166.4, 256.4, 156.0, 257.4)
        ..moveTo(290.2, 170.8)
        ..quadraticBezierTo(270.4, 181.0, 263.1, 195.0)
        ..quadraticBezierTo(261.0, 201.8, 263.1, 208.0)
        ..lineTo(263.1, 249.6)
        ..quadraticBezierTo(247.0, 250.6, 244.4, 255.3)
        ..quadraticBezierTo(244.4, 257.4, 249.6, 257.4)
        ..lineTo(310.4, 257.4)
        ..moveTo(310.4, 257.4)
        ..lineTo(311.0, 215.8)
        ..quadraticBezierTo(311.5, 204.9, 317.7, 204.4)
        ..lineTo(330.2, 204.4)
        ..moveTo(330.2, 204.4)
        ..lineTo(330.2, 250.6)
        ..lineTo(468.0, 250.6)
        ..lineTo(465.4, 106.6)
        ..quadraticBezierTo(464.9, 93.6, 453.4, 93.6)
        ..lineTo(443.6, 93.6)
        ..quadraticBezierTo(432.6, 94.1, 431.1, 105.0)
        ..lineTo(426.4, 179.4)
        ..lineTo(386.9, 179.4)
        ..moveTo(336.4, 250.6)
        ..lineTo(337.5, 257.4)
        ..lineTo(343.7, 257.4)
        ..lineTo(344.8, 250.6)
        ..moveTo(453.4, 250.6)
        ..lineTo(454.5, 257.4)
        ..lineTo(460.7, 257.4)
        ..lineTo(461.8, 250.6);
      return (p, const [], const []);
    case LogoArt.fireStick:
      // Flat side-profile joystick, stick tipped toward MODE, fire trailing
      // behind the knob as if it is moving fast.
      final p = Path()
        ..moveTo(50.0, 150.0)
        ..lineTo(190.0, 150.0)
        ..quadraticBezierTo(204.0, 150.0, 204.0, 164.0)
        ..lineTo(204.0, 176.0)
        ..quadraticBezierTo(204.0, 190.0, 190.0, 190.0)
        ..lineTo(50.0, 190.0)
        ..quadraticBezierTo(36.0, 190.0, 36.0, 176.0)
        ..lineTo(36.0, 164.0)
        ..quadraticBezierTo(36.0, 150.0, 50.0, 150.0)
        ..close()
        ..moveTo(150.0, 150.0)
        ..quadraticBezierTo(150.0, 138.0, 162.0, 138.0)
        ..lineTo(174.0, 138.0)
        ..quadraticBezierTo(186.0, 138.0, 186.0, 150.0)
        ..moveTo(100.0, 150.0)
        ..quadraticBezierTo(102.0, 132.0, 120.0, 132.0)
        ..quadraticBezierTo(138.0, 132.0, 140.0, 150.0)
        ..moveTo(113.0, 133.0)
        ..lineTo(92.0, 80.0)
        ..moveTo(127.0, 133.0)
        ..lineTo(106.0, 78.0)
        ..moveTo(99.0, 79.0)
        ..quadraticBezierTo(76.0, 79.0, 76.0, 56.0)
        ..quadraticBezierTo(76.0, 33.0, 99.0, 33.0)
        ..quadraticBezierTo(122.0, 33.0, 122.0, 56.0)
        ..quadraticBezierTo(122.0, 79.0, 99.0, 79.0)
        ..close()
        ..moveTo(104.0, 34.0)
        ..quadraticBezierTo(140.0, 26.0, 168.0, 30.0)
        ..quadraticBezierTo(200.0, 32.0, 216.0, 4.0)
        ..quadraticBezierTo(220.0, 36.0, 198.0, 48.0)
        ..quadraticBezierTo(236.0, 50.0, 264.0, 24.0)
        ..quadraticBezierTo(264.0, 60.0, 224.0, 70.0)
        ..quadraticBezierTo(260.0, 72.0, 292.0, 56.0)
        ..quadraticBezierTo(278.0, 92.0, 228.0, 94.0)
        ..quadraticBezierTo(182.0, 98.0, 150.0, 86.0)
        ..quadraticBezierTo(130.0, 80.0, 116.0, 74.0)
        ..moveTo(126.0, 48.0)
        ..quadraticBezierTo(152.0, 42.0, 172.0, 48.0)
        ..quadraticBezierTo(190.0, 48.0, 200.0, 32.0)
        ..quadraticBezierTo(202.0, 56.0, 182.0, 62.0)
        ..quadraticBezierTo(206.0, 64.0, 226.0, 56.0)
        ..quadraticBezierTo(214.0, 78.0, 184.0, 80.0)
        ..quadraticBezierTo(152.0, 82.0, 126.0, 66.0);
      return (p, const [], const []);
    case LogoArt.fireStick2:
      // v2: upright joystick in flat side profile, fire trailing from the
      // knob, shaft, boot and base as if it is moving fast.
      final p = Path()
        ..moveTo(50.0, 150.0)
        ..lineTo(190.0, 150.0)
        ..quadraticBezierTo(204.0, 150.0, 204.0, 164.0)
        ..lineTo(204.0, 176.0)
        ..quadraticBezierTo(204.0, 190.0, 190.0, 190.0)
        ..lineTo(50.0, 190.0)
        ..quadraticBezierTo(36.0, 190.0, 36.0, 176.0)
        ..lineTo(36.0, 164.0)
        ..quadraticBezierTo(36.0, 150.0, 50.0, 150.0)
        ..close()
        ..moveTo(54.0, 150.0)
        ..quadraticBezierTo(54.0, 138.0, 66.0, 138.0)
        ..lineTo(78.0, 138.0)
        ..quadraticBezierTo(90.0, 138.0, 90.0, 150.0)
        ..moveTo(100.0, 150.0)
        ..quadraticBezierTo(102.0, 132.0, 120.0, 132.0)
        ..quadraticBezierTo(138.0, 132.0, 140.0, 150.0)
        ..moveTo(113.0, 133.0)
        ..lineTo(113.0, 77.0)
        ..moveTo(127.0, 133.0)
        ..lineTo(127.0, 77.0)
        ..moveTo(120.0, 78.0)
        ..quadraticBezierTo(98.0, 78.0, 98.0, 56.0)
        ..quadraticBezierTo(98.0, 34.0, 120.0, 34.0)
        ..quadraticBezierTo(142.0, 34.0, 142.0, 56.0)
        ..quadraticBezierTo(142.0, 78.0, 120.0, 78.0)
        ..close()
        ..moveTo(132.0, 37.0)
        ..quadraticBezierTo(176.0, 22.0, 214.0, 30.0)
        ..quadraticBezierTo(240.0, 34.0, 256.0, 8.0)
        ..quadraticBezierTo(264.0, 46.0, 232.0, 58.0)
        ..quadraticBezierTo(266.0, 58.0, 292.0, 38.0)
        ..quadraticBezierTo(294.0, 80.0, 254.0, 92.0)
        ..quadraticBezierTo(288.0, 96.0, 318.0, 80.0)
        ..quadraticBezierTo(312.0, 120.0, 270.0, 128.0)
        ..quadraticBezierTo(300.0, 134.0, 326.0, 124.0)
        ..quadraticBezierTo(316.0, 162.0, 272.0, 168.0)
        ..quadraticBezierTo(240.0, 172.0, 204.0, 170.0)
        ..moveTo(127.0, 98.0)
        ..quadraticBezierTo(160.0, 90.0, 188.0, 96.0)
        ..quadraticBezierTo(212.0, 100.0, 228.0, 80.0)
        ..moveTo(140.0, 144.0)
        ..quadraticBezierTo(180.0, 134.0, 214.0, 136.0)
        ..quadraticBezierTo(240.0, 138.0, 256.0, 120.0);
      return (p, const [], const []);
    case LogoArt.fireStick3:
      // v3: upright joystick, three-point flame (wide middle tongue) and a
      // free-floating inner flame V.
      final p = Path()
        ..moveTo(50.0, 150.0)
        ..lineTo(190.0, 150.0)
        ..quadraticBezierTo(204.0, 150.0, 204.0, 164.0)
        ..lineTo(204.0, 176.0)
        ..quadraticBezierTo(204.0, 190.0, 190.0, 190.0)
        ..lineTo(50.0, 190.0)
        ..quadraticBezierTo(36.0, 190.0, 36.0, 176.0)
        ..lineTo(36.0, 164.0)
        ..quadraticBezierTo(36.0, 150.0, 50.0, 150.0)
        ..close()
        ..moveTo(54.0, 150.0)
        ..quadraticBezierTo(54.0, 138.0, 66.0, 138.0)
        ..lineTo(78.0, 138.0)
        ..quadraticBezierTo(90.0, 138.0, 90.0, 150.0)
        ..moveTo(100.0, 150.0)
        ..quadraticBezierTo(102.0, 132.0, 120.0, 132.0)
        ..quadraticBezierTo(138.0, 132.0, 140.0, 150.0)
        ..moveTo(113.0, 133.0)
        ..lineTo(113.0, 77.0)
        ..moveTo(127.0, 133.0)
        ..lineTo(127.0, 77.0)
        ..moveTo(120.0, 78.0)
        ..quadraticBezierTo(98.0, 78.0, 98.0, 56.0)
        ..quadraticBezierTo(98.0, 34.0, 120.0, 34.0)
        ..quadraticBezierTo(142.0, 34.0, 142.0, 56.0)
        ..quadraticBezierTo(142.0, 78.0, 120.0, 78.0)
        ..close()
        ..moveTo(132.0, 37.0)
        ..quadraticBezierTo(176.0, 22.0, 214.0, 30.0)
        ..quadraticBezierTo(240.0, 34.0, 258.0, 8.0)
        ..quadraticBezierTo(266.0, 48.0, 234.0, 60.0)
        ..quadraticBezierTo(288.0, 62.0, 322.0, 42.0)
        ..quadraticBezierTo(328.0, 100.0, 258.0, 116.0)
        ..quadraticBezierTo(296.0, 132.0, 326.0, 120.0)
        ..quadraticBezierTo(316.0, 162.0, 272.0, 168.0)
        ..quadraticBezierTo(240.0, 172.0, 204.0, 170.0)
        ..moveTo(160.0, 94.0)
        ..quadraticBezierTo(194.0, 82.0, 220.0, 86.0)
        ..quadraticBezierTo(240.0, 88.0, 256.0, 76.0)
        ..quadraticBezierTo(250.0, 104.0, 224.0, 114.0)
        ..quadraticBezierTo(198.0, 122.0, 180.0, 136.0);
      return (p, const [], const []);
    case LogoArt.fireStick4:
      // v4: upright joystick, three-point flame (wide middle tongue) and a
      // free-floating inner flame V, tilted slightly clockwise.
      final p = Path()
        ..moveTo(50.0, 150.0)
        ..lineTo(190.0, 150.0)
        ..quadraticBezierTo(204.0, 150.0, 204.0, 164.0)
        ..lineTo(204.0, 176.0)
        ..quadraticBezierTo(204.0, 190.0, 190.0, 190.0)
        ..lineTo(50.0, 190.0)
        ..quadraticBezierTo(36.0, 190.0, 36.0, 176.0)
        ..lineTo(36.0, 164.0)
        ..quadraticBezierTo(36.0, 150.0, 50.0, 150.0)
        ..close()
        ..moveTo(54.0, 150.0)
        ..quadraticBezierTo(54.0, 138.0, 66.0, 138.0)
        ..lineTo(78.0, 138.0)
        ..quadraticBezierTo(90.0, 138.0, 90.0, 150.0)
        ..moveTo(100.0, 150.0)
        ..quadraticBezierTo(102.0, 132.0, 120.0, 132.0)
        ..quadraticBezierTo(138.0, 132.0, 140.0, 150.0)
        ..moveTo(113.0, 133.0)
        ..lineTo(113.0, 77.0)
        ..moveTo(127.0, 133.0)
        ..lineTo(127.0, 77.0)
        ..moveTo(120.0, 78.0)
        ..quadraticBezierTo(98.0, 78.0, 98.0, 56.0)
        ..quadraticBezierTo(98.0, 34.0, 120.0, 34.0)
        ..quadraticBezierTo(142.0, 34.0, 142.0, 56.0)
        ..quadraticBezierTo(142.0, 78.0, 120.0, 78.0)
        ..close()
        ..moveTo(132.0, 37.0)
        ..quadraticBezierTo(176.0, 22.0, 214.0, 30.0)
        ..quadraticBezierTo(240.0, 34.0, 258.0, 8.0)
        ..quadraticBezierTo(266.0, 48.0, 234.0, 60.0)
        ..quadraticBezierTo(288.0, 62.0, 322.0, 42.0)
        ..quadraticBezierTo(328.0, 100.0, 258.0, 116.0)
        ..quadraticBezierTo(296.0, 132.0, 326.0, 120.0)
        ..quadraticBezierTo(316.0, 162.0, 272.0, 168.0)
        ..quadraticBezierTo(240.0, 172.0, 204.0, 170.0)
        ..moveTo(162.0, 88.0)
        ..quadraticBezierTo(197.0, 80.0, 222.0, 87.0)
        ..quadraticBezierTo(242.0, 92.0, 259.0, 82.0)
        ..quadraticBezierTo(250.0, 109.0, 223.0, 116.0)
        ..quadraticBezierTo(202.0, 119.0, 189.0, 126.0);
      return (p, const [], const []);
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
