import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import 'widgets.dart';

/// What the home carousel shows for one system.
class SystemSummary {
  const SystemSummary({
    required this.system,
    required this.gameCount,
    this.photoAsset,
    this.logoFile,
  });

  final RetroSystem system;
  final int gameCount;

  /// Bundled photo for the system, when the app ships one.
  final String? photoAsset;

  /// The user's own logo for the card's title bar (premium); without one
  /// the title bar shows the system's name.
  final File? logoFile;
}

/// The app's bundled asset paths, loaded once from the asset manifest, so
/// cards only try images that actually exist.
class BundledAssets {
  static Future<Set<String>>? _assets;

  static Future<Set<String>> load() =>
      _assets ??= AssetManifest.loadFromAssetBundle(
        rootBundle,
      ).then((m) => m.listAssets().toSet());
}

const Color _electricBlue = Color(0xFF7FE3FF);

/// Pixel width system photos are decoded at: big enough for the largest
/// card on this screen, instead of the photo's full size. Both home layouts
/// use the same width, so a photo is decoded once and shared.
int systemPhotoCacheWidth(BuildContext context) {
  final mq = MediaQuery.of(context);
  final w = math.min(mq.size.width, mq.size.height) * mq.devicePixelRatio;
  return (w * 0.62).round().clamp(64, 1200);
}

/// Decodes [summaries]' photos ahead of time, at [systemPhotoCacheWidth], so
/// cards scrolling into view for the first time don't stall on decoding.
void precacheSystemPhotos(BuildContext context, List<SystemSummary> summaries) {
  final width = systemPhotoCacheWidth(context);
  for (final s in summaries) {
    final asset = s.photoAsset;
    if (asset == null) continue;
    precacheImage(
      ResizeImage(AssetImage(asset), width: width),
      context,
      onError: (_, _) {},
    );
  }
}

/// Card frame color on the home carousel: a warm cream, like the
/// Intellivision's gold trim.
const Color cardCream = Color(0xFFF5F0DC);

/// Cover-flow carousel: the centered card faces the viewer and its
/// neighbours angle away in 3D. Tapping a side card brings it to the
/// center; tapping the centered card calls [onOpen].
class SystemCarousel extends StatefulWidget {
  const SystemCarousel({
    super.key,
    required this.systems,
    required this.onOpen,
    this.onLongPress,
  });

  final List<SystemSummary> systems;
  final ValueChanged<SystemSummary> onOpen;

  /// Long press on a card (e.g. to change its logo).
  final ValueChanged<SystemSummary>? onLongPress;

  /// Height of the centred card in a carousel [height] tall.
  static double cardHeightFor(double height) => math.min(height * 0.62, 440.0);

  /// Gap from the card to the page indicator, and the indicator's fixed
  /// height (room for the dots or the "3 / 24" counter).
  static const double _dotsGap = 20;
  static const double _dotsHeight = 18;

  /// Distance from the top of a carousel [height] tall to the top of its
  /// cards (the card, gap and dots are centred vertically).
  static double cardTopFor(double height) =>
      (height - cardHeightFor(height) - _dotsGap - _dotsHeight) / 2;

  @override
  State<SystemCarousel> createState() => _SystemCarouselState();
}

class _SystemCarouselState extends State<SystemCarousel> {
  static const _fraction = 0.62;
  final _controller = PageController(viewportFraction: _fraction);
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
        final cardHeight = SystemCarousel.cardHeightFor(constraints.maxHeight);
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: cardHeight,
              child: PageView.builder(
                controller: _controller,
                // Snapping is done by the physics, so a hard swipe can roll
                // through several cards before it settles on one.
                pageSnapping: false,
                physics: const MomentumPagePhysics(viewportFraction: _fraction),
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
                    onLongPress: widget.onLongPress == null
                        ? null
                        : () => widget.onLongPress!(widget.systems[i]),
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
            const SizedBox(height: SystemCarousel._dotsGap),
            SizedBox(
              height: SystemCarousel._dotsHeight,
              child: Center(
                child: _PageIndicator(count: n, active: _page),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Page physics with momentum: a fling coasts as far as its speed carries it,
/// slows down, and comes to rest exactly on the nearest card. A gentle swipe
/// moves one card; a hard one can roll through many.
class MomentumPagePhysics extends ScrollPhysics {
  const MomentumPagePhysics({required this.viewportFraction, super.parent});

  final double viewportFraction;

  /// How quickly a fling loses speed: the fraction of velocity left after one
  /// second. Lower stops sooner. Distance coasted is about velocity / 2.
  static const double drag = 0.135;

  @override
  MomentumPagePhysics applyTo(ScrollPhysics? ancestor) => MomentumPagePhysics(
    viewportFraction: viewportFraction,
    parent: buildParent(ancestor),
  );

  double _pageExtent(ScrollMetrics m) => m.viewportDimension * viewportFraction;

  /// The page a fling from [m] at [velocity] would coast to, rounded to a card.
  double targetPixels(ScrollMetrics m, double velocity) {
    final extent = _pageExtent(m);
    final coast = velocity.abs() < toleranceFor(m).velocity
        ? m.pixels
        : FrictionSimulation(drag, m.pixels, velocity).finalX;
    var page = (coast / extent).roundToDouble();
    // A deliberate flick always moves at least one card.
    final current = m.pixels / extent;
    if (velocity.abs() > 300) {
      page = velocity > 0
          ? math.max(page, current.floorToDouble() + 1)
          : math.min(page, current.ceilToDouble() - 1);
    }
    return (page * extent).clamp(m.minScrollExtent, m.maxScrollExtent);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange ||
        (velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    final target = targetPixels(position, velocity);
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    final towards = (target - position.pixels).sign;
    // Coast to the card, slowing to a stop right on it.
    if (velocity.sign == towards && velocity.abs() > 600) {
      return FrictionSimulation.through(
        position.pixels,
        target,
        velocity,
        towards * tolerance.velocity,
      );
    }
    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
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
/// photo in the middle, and its game count at the bottom.
class SystemCard extends StatelessWidget {
  const SystemCard({super.key, required this.summary});

  final SystemSummary summary;

  @override
  Widget build(BuildContext context) {
    final system = summary.system;
    final count = summary.gameCount;
    final stats = '$count game${count == 1 ? '' : 's'}';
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
          boxShadow: const [
            BoxShadow(color: Color(0x55F5F0DC), blurRadius: 16),
          ],
        ),
        // The frame is painted over the contents, so the accent strip can't
        // cover it at the top corners.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: cardCream, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            accentBar(system.accentColors, height: 10),
            Container(
              color: const Color(0xFF1A1A1A),
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
              child: summary.logoFile == null
                  ? SystemCardTitle(system.name)
                  : SizedBox(
                      height: SystemCardTitle.height,
                      child: Image.file(
                        summary.logoFile!,
                        cacheHeight:
                            (SystemCardTitle.height *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                        fit: BoxFit.contain,
                        semanticLabel: system.name,
                        errorBuilder: (_, _, _) => SystemCardTitle(system.name),
                      ),
                    ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: summary.photoAsset == null
                    ? placeholder
                    : Image.asset(
                        summary.photoAsset!,
                        fit: BoxFit.contain,
                        cacheWidth: systemPhotoCacheWidth(context),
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

/// A card's system name: one line when it fits; otherwise two lines (split
/// at " / " when there is one, else at the most central space), shrunk only
/// as far as needed to fit the title bar.
class SystemCardTitle extends StatelessWidget {
  const SystemCardTitle(this.name, {super.key});

  final String name;

  static const double height = 48;
  static const TextStyle style = TextStyle(
    fontFamily: 'Righteous',
    fontSize: 20,
    letterSpacing: 1,
    height: 1.1,
    color: Colors.white,
  );

  /// Splits [name] into two lines for a title that doesn't fit on one.
  static String twoLines(String name) {
    final slash = name.indexOf(' / ');
    if (slash > 0) {
      return '${name.substring(0, slash)} /\n${name.substring(slash + 3)}';
    }
    final mid = name.length / 2;
    var best = -1;
    for (var i = 0; i < name.length; i++) {
      if (name[i] == ' ' &&
          (best < 0 || (i - mid).abs() < (best - mid).abs())) {
        best = i;
      }
    }
    if (best < 0) return name;
    return '${name.substring(0, best)}\n${name.substring(best + 1)}';
  }

  @override
  Widget build(BuildContext context) {
    final upper = name.toUpperCase();
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final oneLine = TextPainter(
            text: TextSpan(text: upper, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          final fits = oneLine.width <= constraints.maxWidth;
          oneLine.dispose();
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                fits ? upper : twoLines(name).toUpperCase(),
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
          );
        },
      ),
    );
  }
}
