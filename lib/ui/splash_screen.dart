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
                    FractionallySizedBox(widthFactor: 0.92, child: _Slogan()),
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

/// "Your scores, simply logged." in the Atari 8-bit system font, scaled to
/// sit just inside the logo's width.
class _Slogan extends StatelessWidget {
  const _Slogan();

  static const String text = 'Your scores, simply logged.';

  @override
  Widget build(BuildContext context) {
    return const FittedBox(
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'EightBitAtari',
          fontSize: 16,
          height: 1.0,
          color: Color(0xF2FFFFFF),
          shadows: [
            Shadow(color: Color(0xCC000000), offset: Offset(0, 1.5)),
          ],
        ),
      ),
    );
  }
}
