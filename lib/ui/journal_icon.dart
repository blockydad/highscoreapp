import 'package:material_ui/material_ui.dart';

/// A small journal with a pencil across it, drawn in the current icon color.
class JournalIcon extends StatelessWidget {
  const JournalIcon({super.key, this.size, this.color});

  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    return CustomPaint(
      size: Size.square(s),
      painter: _JournalPainter(color ?? theme.color ?? Colors.black),
    );
  }
}

class _JournalPainter extends CustomPainter {
  _JournalPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    // Own layer, so the knock-outs below only clear the icon, not the bar.
    canvas.saveLayer(
      const Rect.fromLTWH(0, 0, 24, 24),
      Paint()..color = Color.fromRGBO(0, 0, 0, color.a),
    );
    final solid = color.withValues(alpha: 1);
    final line = Paint()
      ..color = solid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = solid;

    // Journal cover with a spine band and two ruled lines.
    canvas.drawRRect(
      RRect.fromLTRBR(3.5, 2.5, 16.5, 21.5, const Radius.circular(1.8)),
      line,
    );
    canvas.drawRect(const Rect.fromLTRB(3.5, 2.5, 6.5, 21.5), fill);
    canvas.drawLine(const Offset(9, 7.5), const Offset(14, 7.5), line);
    canvas.drawLine(const Offset(9, 11), const Offset(13, 11), line);

    // Pencil laid diagonally across the lower right corner.
    canvas.save();
    canvas.translate(16.5, 15);
    canvas.rotate(-0.85);
    final body = Path()
      ..moveTo(-6.5, -1.9)
      ..lineTo(4.5, -1.9)
      ..lineTo(7.5, 0)
      ..lineTo(4.5, 1.9)
      ..lineTo(-6.5, 1.9)
      ..close();
    // Knock out a gap so the pencil reads against the journal outline.
    canvas.drawPath(
      body,
      Paint()
        ..blendMode = BlendMode.clear
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    canvas.drawPath(body, fill);
    canvas.drawLine(
      const Offset(4.5, -1.9),
      const Offset(4.5, 1.9),
      Paint()
        ..blendMode = BlendMode.clear
        ..strokeWidth = 0.9,
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_JournalPainter old) => old.color != color;
}

/// "Back to Journal": returns straight to the home carousel from anywhere.
class BackToJournalButton extends StatelessWidget {
  const BackToJournalButton({super.key});

  static const Color _blue = Color(0xFF7FE3FF);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      elevation: 4,
      shape: const StadiumBorder(side: BorderSide(color: _blue, width: 2)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).popUntil((route) => route.isFirst),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              JournalIcon(color: _blue),
              SizedBox(width: 8),
              Text(
                'Back to Journal',
                style: TextStyle(
                  fontFamily: 'Righteous',
                  fontSize: 15,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The floating row for every screen but home: Back to Journal on the left
/// and the screen's own action button (if any) on the right. Sharing one row
/// keeps the two from overlapping on narrow screens or with large text. Use
/// with [FloatingActionButtonLocation.centerFloat].
Widget backToJournalRow({Widget? action}) => _BackToJournalRow(action);

class _BackToJournalRow extends StatelessWidget {
  const _BackToJournalRow(this.action);

  final Widget? action;

  @override
  Widget build(BuildContext context) {
    // The floating-button slot sizes its child loosely, so give the row the
    // full width explicitly to pin the action button to the right edge.
    return SizedBox(
      width: MediaQuery.sizeOf(context).width - 32,
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              heightFactor: 1,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: BackToJournalButton(),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// Bottom padding for scrolling content so its last item can clear the row
/// (the button's height and margin) when scrolled to the end.
const double backToJournalClearance = 112;

/// [backToJournalClearance] plus the phone's navigation bar, which the
/// floating row sits above.
double backToJournalPadding(BuildContext context) =>
    backToJournalClearance + MediaQuery.viewPaddingOf(context).bottom;
