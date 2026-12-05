import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../store.dart';
import 'premium.dart';

/// One point on the chart.
class HistoryPoint {
  const HistoryPoint(this.date, this.score, {this.isBest = false});

  final DateTime date;
  final int score;

  /// True when this score set a new personal best at the time.
  final bool isBest;
}

/// Scores in date order, each marked if it beat every score before it.
List<HistoryPoint> historyPoints(List<ScoreEntry> scores) {
  final sorted = [...scores]
    ..sort((a, b) {
      final d = a.achievedOn.compareTo(b.achievedOn);
      return d != 0 ? d : a.id.compareTo(b.id);
    });
  var best = -1;
  return [
    for (final s in sorted)
      HistoryPoint(
        DateTime.tryParse(s.achievedOn) ?? DateTime(1970),
        s.score,
        isBest: s.score > best && (best = s.score) >= 0,
      ),
  ];
}

/// Premium: the score history panel on a game's screen. A chart of every
/// score over time with the personal-best line, filterable by mode and
/// difficulty. Free users see a locked preview.
class ScoreHistoryPanel extends StatefulWidget {
  const ScoreHistoryPanel({
    super.key,
    required this.store,
    required this.scores,
  });

  final AppStore store;
  final List<ScoreEntry> scores;

  @override
  State<ScoreHistoryPanel> createState() => _ScoreHistoryPanelState();
}

class _ScoreHistoryPanelState extends State<ScoreHistoryPanel> {
  String? _filter;

  static String? _keyOf(ScoreEntry s) {
    final parts = [
      if (s.modeLabel != null) s.modeLabel!,
      if (s.difficultyLabel != null) s.difficultyLabel!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final premium = widget.store.isPremium;
    final filters = {
      for (final s in widget.scores)
        if (_keyOf(s) != null) _keyOf(s)!,
    }.toList()
      ..sort();
    if (_filter != null && !filters.contains(_filter)) _filter = null;
    final shown = premium
        ? widget.scores
            .where((s) => _filter == null || _keyOf(s) == _filter)
            .toList()
        : const <ScoreEntry>[];
    final points = premium ? historyPoints(shown) : _samplePoints;
    final fmt = NumberFormat('#,##0');
    final best = points.isEmpty ? null : points.map((p) => p.score).reduce(math.max);
    final firstBest = points.isEmpty ? null : points.first.score;
    final gain = best != null && firstBest != null && firstBest > 0
        ? ((best - firstBest) / firstBest * 100).round()
        : null;

    final panel = Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cream, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const NeonIcon(Icons.show_chart, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Score history',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Righteous',
                    fontSize: 17,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!premium) const PremiumTag(small: true, color: neonBlue),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Stat(label: 'BEST', value: best == null ? '–' : fmt.format(best)),
              _Stat(label: 'SCORES', value: '${points.length}'),
              _Stat(
                label: 'SINCE FIRST',
                value: gain == null ? '–' : '${gain >= 0 ? '+' : ''}$gain%',
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 160,
            child: CustomPaint(
              size: Size.infinite,
              painter: ScoreChartPainter(points),
            ),
          ),
          if (premium && filters.isNotEmpty) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final f in [null, ...filters])
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(f ?? 'All'),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: _filter == f ? Colors.black : Colors.white,
                        ),
                        selectedColor: neonBlue,
                        backgroundColor: Colors.black,
                        side: const BorderSide(color: Colors.white24),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
    if (premium) return panel;
    // Free: a dimmed sample with an unlock button over it.
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0.35, child: ExcludeSemantics(child: panel)),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const NeonIcon(Icons.lock, size: 28),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: neonBlue,
                foregroundColor: Colors.black,
              ),
              onPressed: () => showUpgradePrompt(
                context,
                widget.store,
                PremiumFeature.stats,
              ),
              child: const Text('Unlock score history'),
            ),
          ],
        ),
      ],
    );
  }

  static final List<HistoryPoint> _samplePoints = historyPoints([
    for (final (i, d, v) in [
      (1, '2026-01-04', 8200),
      (2, '2026-01-19', 11900),
      (3, '2026-02-02', 10400),
      (4, '2026-02-20', 15350),
      (5, '2026-03-08', 14100),
      (6, '2026-03-30', 19800),
      (7, '2026-04-12', 23450),
    ])
      ScoreEntry(
        id: i,
        gameId: 0,
        score: v,
        achievedOn: d,
        createdAt: d,
      ),
  ]);
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'EightBitAtari',
              fontSize: 9,
              color: Colors.white54,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'Righteous',
              fontSize: 18,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Every score as a dot over time, with the personal-best progression as a
/// glowing electric-blue step line. Dots that set a new best are blue.
class ScoreChartPainter extends CustomPainter {
  ScoreChartPainter(this.points);

  final List<HistoryPoint> points;

  static const double _left = 44;
  static const double _bottom = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final plot = Rect.fromLTRB(_left, 6, size.width - 8, size.height - _bottom);
    final grid = Paint()
      ..color = Colors.white12
      ..strokeWidth = 1;
    final maxScore = points.isEmpty
        ? 100
        : points.map((p) => p.score).reduce(math.max);
    final top = _niceCeil(maxScore <= 0 ? 100 : maxScore * 1.08);
    final compact = NumberFormat.compact();
    for (var i = 0; i <= 3; i++) {
      final y = plot.bottom - plot.height * i / 3;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _text(
        canvas,
        compact.format(top * i / 3),
        Offset(plot.left - 6, y),
        align: Alignment.centerRight,
      );
    }
    if (points.isEmpty) {
      _text(
        canvas,
        'No scores yet',
        plot.center,
        align: Alignment.center,
        size: 12,
      );
      return;
    }
    final t0 = points.first.date.millisecondsSinceEpoch.toDouble();
    final t1 = points.last.date.millisecondsSinceEpoch.toDouble();
    double x(DateTime d) => t1 == t0
        ? plot.center.dx
        : plot.left +
            plot.width * (d.millisecondsSinceEpoch - t0) / (t1 - t0);
    double y(int v) => plot.bottom - plot.height * v / top;

    // Personal-best step line.
    final line = Path();
    var best = -1;
    for (final p in points) {
      if (p.score <= best) continue;
      if (best < 0) {
        line.moveTo(x(p.date), y(p.score));
      } else {
        line.lineTo(x(p.date), y(best));
        line.lineTo(x(p.date), y(p.score));
      }
      best = p.score;
    }
    line.lineTo(plot.right, y(best));
    for (final (blur, alpha) in [(6.0, 0.6), (0.0, 1.0)]) {
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = neonBlue.withValues(alpha: alpha)
          ..maskFilter =
              blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null,
      );
    }
    for (final p in points) {
      final c = Offset(x(p.date), y(p.score));
      canvas.drawCircle(
        c,
        p.isBest ? 4.5 : 3.5,
        Paint()..color = p.isBest ? neonBlue : Colors.white60,
      );
      if (p.isBest) {
        canvas.drawCircle(c, 2, Paint()..color = Colors.black);
      }
    }
    final dates = DateFormat.yMMM();
    _text(
      canvas,
      dates.format(points.first.date),
      Offset(plot.left, size.height - 2),
      align: Alignment.bottomLeft,
    );
    if (t1 != t0) {
      _text(
        canvas,
        dates.format(points.last.date),
        Offset(plot.right, size.height - 2),
        align: Alignment.bottomRight,
      );
    }
  }

  static double _niceCeil(double v) {
    final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
    for (final m in [1, 1.5, 2, 3, 4, 5, 6, 8, 10]) {
      if (m * exp >= v) return m * exp;
    }
    return 10 * exp;
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at, {
    required Alignment align,
    double size = 10,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: 'Righteous',
          fontSize: size,
          color: Colors.white54,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = at.dx - tp.width * (align.x + 1) / 2;
    final dy = at.dy - tp.height * (align.y + 1) / 2;
    tp.paint(canvas, Offset(dx, dy));
    tp.dispose();
  }

  @override
  bool shouldRepaint(ScoreChartPainter old) => old.points != points;
}
