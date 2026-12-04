import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import 'widgets.dart';

/// What the home carousel shows for one system.
class SystemSummary {
  const SystemSummary({
    required this.system,
    required this.gameCount,
    this.bestScore,
  });

  final RetroSystem system;
  final int gameCount;
  final int? bestScore;
}

const Color _electricBlue = Color(0xFF7FE3FF);

/// Cover-flow carousel: the centered card faces the viewer and its
/// neighbours angle away in 3D. Tapping a side card brings it to the
/// center; tapping the centered card calls [onOpen].
class SystemCarousel extends StatefulWidget {
  const SystemCarousel({
    super.key,
    required this.systems,
    required this.onOpen,
  });

  final List<SystemSummary> systems;
  final ValueChanged<SystemSummary> onOpen;

  @override
  State<SystemCarousel> createState() => _SystemCarouselState();
}

class _SystemCarouselState extends State<SystemCarousel> {
  final _controller = PageController(viewportFraction: 0.62);
  int _page = 0;

  @override
  void didUpdateWidget(SystemCarousel old) {
    super.didUpdateWidget(old);
    final last = widget.systems.length - 1;
    if (_page > last && last >= 0) {
      _page = last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller.hasClients) _controller.jumpToPage(last);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _pageValue() {
    if (_controller.hasClients && _controller.position.haveDimensions) {
      return _controller.page ?? _page.toDouble();
    }
    return _page.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.systems.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardHeight = math.min(constraints.maxHeight * 0.62, 440.0);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: cardHeight,
              child: PageView.builder(
                controller: _controller,
                itemCount: n,
                clipBehavior: Clip.none,
                onPageChanged: (p) => setState(() => _page = p),
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final diff = (i - _pageValue()).clamp(-1.0, 1.0);
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..rotateY(-diff * 0.75)
                        ..scaleByDouble(
                          1 - diff.abs() * 0.12,
                          1 - diff.abs() * 0.12,
                          1,
                          1,
                        ),
                      child: child,
                    );
                  },
                  child: GestureDetector(
                    onTap: () {
                      if (i == _page) {
                        widget.onOpen(widget.systems[i]);
                      } else {
                        _controller.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOut,
                        );
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: SystemCard(summary: widget.systems[i]),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _PageIndicator(count: n, active: _page),
          ],
        );
      },
    );
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.count, required this.active});

  final int count;
  final int active;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox(height: 8);
    if (count > 10) {
      return Text(
        '${active + 1} / $count',
        style: const TextStyle(color: Colors.white70, fontSize: 13),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == active ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == active ? _electricBlue : Colors.white54,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}

/// A system's card: accent blocks and name across the top, the system's
/// photo in the middle, and its game count and best score at the bottom.
class SystemCard extends StatelessWidget {
  const SystemCard({super.key, required this.summary});

  final SystemSummary summary;

  @override
  Widget build(BuildContext context) {
    final system = summary.system;
    final count = summary.gameCount;
    final best = summary.bestScore;
    final stats = [
      '$count game${count == 1 ? '' : 's'}',
      if (best != null) 'best ${NumberFormat('#,##0').format(best)}',
    ].join('  ·  ');
    const placeholder = Center(
      child: Icon(
        Icons.videogame_asset_outlined,
        size: 84,
        color: Color(0x66FFFFFF),
      ),
    );
    return Semantics(
      button: true,
      label: system.name,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _electricBlue, width: 1.5),
          boxShadow: const [
            BoxShadow(color: Color(0x557FE3FF), blurRadius: 16),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            accentBar(system.accentColors, height: 10),
            Container(
              color: const Color(0xFF1A1A1A),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              child: Text(
                system.name.toUpperCase(),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Righteous',
                  fontSize: 20,
                  letterSpacing: 1,
                  color: Colors.white,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: system.imageAsset == null
                    ? placeholder
                    : Image.asset(
                        system.imageAsset!,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => placeholder,
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
              child: Text(
                stats,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
