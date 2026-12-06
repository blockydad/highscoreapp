import 'package:material_ui/material_ui.dart';

import '../premium.dart';

/// The Game Rooms icon: a couch, for playing with friends, with an
/// electric-blue "+" on its backrest. Drawn in the current icon color.
class CouchPlusIcon extends StatelessWidget {
  const CouchPlusIcon({super.key, this.size, this.color, this.plusColor = neonBlue});

  final double? size;
  final Color? color;
  final Color plusColor;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(s),
        painter: _CouchPainter(color ?? theme.color ?? Colors.white, plusColor),
      ),
    );
  }
}

class _CouchPainter extends CustomPainter {
  _CouchPainter(this.color, this.plusColor);

  final Color color;
  final Color plusColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Backrest.
    canvas.drawPath(
      Path()
        ..moveTo(5, 11.5)
        ..lineTo(5, 7.5)
        ..arcToPoint(const Offset(7, 5.5), radius: const Radius.circular(2))
        ..lineTo(17, 5.5)
        ..arcToPoint(const Offset(19, 7.5), radius: const Radius.circular(2))
        ..lineTo(19, 11.5),
      line,
    );
    // Arms and seat.
    canvas.drawPath(
      Path()
        ..moveTo(4.5, 10.5)
        ..arcToPoint(const Offset(2.5, 12.5), radius: const Radius.circular(2), clockwise: false)
        ..lineTo(2.5, 17)
        ..lineTo(21.5, 17)
        ..lineTo(21.5, 12.5)
        ..arcToPoint(const Offset(17.5, 12.5), radius: const Radius.circular(2), clockwise: false)
        ..lineTo(17.5, 14.5)
        ..lineTo(6.5, 14.5)
        ..lineTo(6.5, 12.5)
        ..arcToPoint(const Offset(4.5, 10.5), radius: const Radius.circular(2), clockwise: false)
        ..close(),
      line,
    );
    // Legs.
    canvas.drawLine(const Offset(5, 17), const Offset(5, 19), line);
    canvas.drawLine(const Offset(19, 17), const Offset(19, 19), line);
    // The "+".
    final plus = Paint()
      ..color = plusColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(12, 7.2), const Offset(12, 11.8), plus);
    canvas.drawLine(const Offset(9.7, 9.5), const Offset(14.3, 9.5), plus);
  }

  @override
  bool shouldRepaint(_CouchPainter old) =>
      old.color != color || old.plusColor != plusColor;
}
