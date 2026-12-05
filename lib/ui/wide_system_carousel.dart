import 'package:material_ui/material_ui.dart';

import 'system_carousel.dart';
import 'widgets.dart';

/// The home screen's other layout: wide system cards in a vertical carousel.
/// The card in the middle is in focus; tap it to open the system, or tap
/// one above or below to bring it into focus.
class VerticalSystemCarousel extends StatefulWidget {
  const VerticalSystemCarousel({
    super.key,
    required this.systems,
    required this.onOpen,
  });

  final List<SystemSummary> systems;
  final ValueChanged<SystemSummary> onOpen;

  /// Height of a wide card [width] wide (photo and title side by side).
  static double cardHeightFor(double width) =>
      (width * 0.5).clamp(150.0, 230.0);

  /// Space between cards.
  static const double gap = 18;

  @override
  State<VerticalSystemCarousel> createState() => _VerticalSystemCarouselState();
}

class _VerticalSystemCarouselState extends State<VerticalSystemCarousel> {
  PageController? _controller;
  double _fraction = 0;
  int _page = 0;

  PageController _controllerFor(double fraction) {
    if (_controller == null || (fraction - _fraction).abs() > 0.001) {
      final old = _controller;
      _controller = PageController(
        viewportFraction: fraction,
        initialPage: _page,
      );
      _fraction = fraction;
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    return _controller!;
  }

  @override
  void didUpdateWidget(VerticalSystemCarousel old) {
    super.didUpdateWidget(old);
    final last = widget.systems.length - 1;
    if (_page > last && last >= 0) {
      _page = last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_controller?.hasClients ?? false) _controller!.jumpToPage(last);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  double _pageValue(PageController c) {
    if (c.hasClients && c.position.haveDimensions) {
      return c.page ?? _page.toDouble();
    }
    return _page.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.systems.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 36;
        final cardHeight = VerticalSystemCarousel.cardHeightFor(width);
        final extent = cardHeight + VerticalSystemCarousel.gap;
        final fraction = (extent / constraints.maxHeight).clamp(0.1, 1.0);
        final controller = _controllerFor(fraction);
        return ShaderMask(
          // Cards fade out before they reach the heading above, and just at
          // the very bottom of the screen.
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x00FFFFFF),
              Color(0xFFFFFFFF),
              Color(0xFFFFFFFF),
              Color(0x00FFFFFF),
            ],
            stops: [0, 0.14, 0.96, 1],
          ).createShader(rect),
          blendMode: BlendMode.dstIn,
          child: PageView.builder(
            key: const Key('vertical-carousel'),
            controller: controller,
            scrollDirection: Axis.vertical,
            pageSnapping: false,
            physics: MomentumPagePhysics(viewportFraction: fraction),
            itemCount: n,
            // Clipped to the carousel's own area, so no card is ever drawn
            // over the Game Journal heading.
            clipBehavior: Clip.hardEdge,
            onPageChanged: (p) => setState(() => _page = p),
            itemBuilder: (context, i) => AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                final diff = (i - _pageValue(controller)).clamp(-1.0, 1.0);
                final scale = 1 - diff.abs() * 0.1;
                // Cards out of focus are dimmed (not made see-through, which
                // would let the woodgrain show through the black).
                final dim = (diff.abs() * 0.45 * 255).round();
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateX(diff * 0.45)
                    ..scaleByDouble(scale, scale, 1, 1),
                  child: ColorFiltered(
                    colorFilter: ColorFilter.mode(
                      Color.fromARGB(dim, 0, 0, 0),
                      BlendMode.srcATop,
                    ),
                    child: child,
                  ),
                );
              },
              child: Center(
                child: GestureDetector(
                  onTap: () {
                    if (i == _page) {
                      widget.onOpen(widget.systems[i]);
                    } else {
                      controller.animateToPage(
                        i,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: SizedBox(
                      height: cardHeight,
                      child: WideSystemCard(summary: widget.systems[i]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A system's wide card: accent blocks across the top, the system's photo on
/// the left, and its name (or the user's logo) and game count on the right.
class WideSystemCard extends StatelessWidget {
  const WideSystemCard({super.key, required this.summary});

  final SystemSummary summary;

  @override
  Widget build(BuildContext context) {
    final system = summary.system;
    final count = summary.gameCount;
    const placeholder = Center(
      child: Icon(
        Icons.videogame_asset_outlined,
        size: 64,
        color: Color(0x66FFFFFF),
      ),
    );
    final title = summary.logoFile == null
        ? SystemCardTitle(system.name)
        : SizedBox(
            height: SystemCardTitle.height,
            child: Image.file(
              summary.logoFile!,
              fit: BoxFit.contain,
              semanticLabel: system.name,
              errorBuilder: (_, _, _) => SystemCardTitle(system.name),
            ),
          );
    return Semantics(
      button: true,
      label: system.name,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(color: Color(0x55F5F0DC), blurRadius: 16),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardCream, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            accentBar(system.accentColors, height: 8),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 11,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: summary.photoAsset == null
                          ? placeholder
                          : Image.asset(
                              summary.photoAsset!,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => placeholder,
                            ),
                    ),
                  ),
                  Container(width: 1, color: const Color(0x22FFFFFF)),
                  Expanded(
                    flex: 9,
                    child: ColoredBox(
                      color: const Color(0xFF111111),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 10, 10, 10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            title,
                            const SizedBox(height: 10),
                            Text(
                              '$count game${count == 1 ? '' : 's'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
