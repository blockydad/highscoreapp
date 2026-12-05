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
                    SizedBox(height: 22),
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
/// letters span exactly the width of "JOURNAL" in the logo above.
class _Slogan extends StatelessWidget {
  const _Slogan();

  static const String text = 'Your scores, simply logged.';

  // Measured from the bundled fonts (in ems, kerning applied):
  // "JOURNAL" in Righteous advances 4.4473 and its ink runs 0.0098..4.4395;
  // the logo is exactly as wide as that advance.
  static const double _journalAdvance = 4.447265625;
  static const double _journalInkLeft = 0.009765625;
  static const double _journalInkWidth = 4.4296875;
  // The slogan in EightBit Atari advances 27.0 and its ink runs 0.125..26.625.
  static const double _sloganInkLeft = 0.125;
  static const double _sloganInkWidth = 26.5;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final logoWidth = constraints.maxWidth;
        final em = logoWidth / _journalAdvance;
        final fontSize = em * _journalInkWidth / _sloganInkWidth;
        final dx = em * _journalInkLeft - fontSize * _sloganInkLeft;
        return SizedBox(
          width: logoWidth,
          height: fontSize,
          child: OverflowBox(
            minWidth: 0,
            maxWidth: double.infinity,
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: Offset(dx, 0),
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontFamily: 'EightBitAtari',
                  fontSize: fontSize,
                  height: 1.0,
                  color: const Color(0xF2FFFFFF),
                  shadows: const [
                    Shadow(color: Color(0xCC000000), offset: Offset(0, 1.5)),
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
