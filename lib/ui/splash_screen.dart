import 'package:material_ui/material_ui.dart';

import 'logo.dart';

/// Brief splash: the Game Journal logo on burl woodgrain (fading in from the
/// black native launch screen), then a fade to [next].
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.next,
    this.duration = const Duration(milliseconds: 1600),
  });

  final WidgetBuilder next;
  final Duration duration;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeIn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  )..forward();

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.duration, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (context, _, _) => widget.next(context),
          transitionsBuilder: (context, animation, _, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    });
  }

  static const woodAsset = AssetImage('assets/images/burl.jpg');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(woodAsset, context);
  }

  @override
  void dispose() {
    _fadeIn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: FadeTransition(
        opacity: _fadeIn,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Image(image: woodAsset, fit: BoxFit.cover),
            const ColoredBox(color: Color(0x26000000)),
            // Soft dark pool behind the logo keeps the white and blue legible.
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  radius: 0.75,
                  colors: [Color(0xB0000000), Color(0x00000000)],
                ),
              ),
            ),
            Center(
              child: FractionallySizedBox(
                widthFactor: 0.76,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    GameJournalLogo(),
                    _Slogan(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Your scores, simply logged." in the Atari 8-bit system font, sized so its
/// letters span exactly the width of "JOURNAL" in the logo above, and tucked
/// up under it with the same gap that separates GAME from JOURNAL.
class _Slogan extends StatelessWidget {
  const _Slogan();

  static const List<String> words = ['Your', 'scores,', 'simply', 'logged.'];

  // Righteous, in logo units (the logo is laid out at font size 100, so its
  // natural width is the advance of "JOURNAL", 444.73 units):
  static const double _logoWidth = 444.7265625;
  static const double _journalInkLeft = 0.9765625;
  static const double _journalInkWidth = 442.96875;
  // JOURNAL's baseline sits at 163.32 and the logo box ends at 184. GAME's
  // baseline to JOURNAL's cap top is 14.0 units; the slogan's caps start the
  // same distance below JOURNAL's baseline.
  static const double _logoHeight = 184;
  static const double _sloganCapTop = 163.32 + 14.0;

  // EightBit Atari is an 8x8 monospace pixel font (1 em = 8 pixels). Letters
  // keep 1 pixel blank either side; the Y starts 1 pixel in and the final
  // period leaves 3 pixels after it. Caps start 1 pixel below the top of a
  // height-1.0 line box.
  static const double _wordGapEm = 0.5;
  static const double _firstInkEm = 0.125;
  static const double _lastTrailEm = 0.375;
  static const double _capTopEm = 0.125;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final unit = width / _logoWidth;
        final chars = words.fold<int>(0, (n, w) => n + w.length);
        final spanEm = chars +
            _wordGapEm * (words.length - 1) -
            _firstInkEm -
            _lastTrailEm;
        final fontSize = _journalInkWidth * unit / spanEm;
        final dx = _journalInkLeft * unit - _firstInkEm * fontSize;
        final dy = (_sloganCapTop - _logoHeight) * unit - _capTopEm * fontSize;
        final style = TextStyle(
          fontFamily: 'EightBitAtari',
          fontSize: fontSize,
          height: 1.0,
          color: const Color(0xF2FFFFFF),
          shadows: const [
            Shadow(color: Color(0xCC000000), offset: Offset(0, 1.5)),
          ],
        );
        return Semantics(
          label: words.join(' '),
          excludeSemantics: true,
          child: SizedBox(
            width: width,
            height: fontSize,
            // Unbounded so neither the row nor the descenders get clipped.
            child: OverflowBox(
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: Offset(dx, dy),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < words.length; i++) ...[
                      if (i > 0) SizedBox(width: _wordGapEm * fontSize),
                      Text(words[i], maxLines: 1, softWrap: false, style: style),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
