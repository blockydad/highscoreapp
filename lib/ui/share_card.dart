import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models.dart';
import '../services/media_paths.dart';
import '../services/twin_galaxies/tg_models.dart';
import '../store.dart';
import 'logo.dart';
import 'premium.dart';
import 'widgets.dart';

/// Premium: preview a score as a styled card and share it as an image.
Future<void> openShareCard(
  BuildContext context,
  AppStore store, {
  required Game game,
  required RetroSystem? system,
  required ScoreEntry score,
  required bool isPersonalBest,
  bool journalNotice = false,
}) async {
  if (!await requirePremium(context, store, PremiumFeature.shareCard)) return;
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ShareCardScreen(
        card: ShareCard(
          game: game,
          system: system,
          score: score,
          isPersonalBest: isPersonalBest,
          journalNotice: journalNotice,
        ),
      ),
    ),
  );
}

class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key, required this.card});

  final ShareCard card;

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final boundary =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // 360 x 450 logical pixels -> a 1080 x 1350 image.
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'attract-mode-score.png'));
      await file.writeAsBytes(png!.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: '${widget.card.game.name}: '
              '${NumberFormat('#,##0').format(widget.card.score.score)}'
              '${widget.card.journalNotice ? '\n$tgJournalNotice' : ''}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Share card'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FittedBox(
                    child: RepaintBoundary(key: _key, child: widget.card),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: NeonButton(
                label: 'Share',
                busy: _busy,
                onPressed: _share,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The share image itself, 360 x 450 (4:5, the shape social apps like).
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.game,
    required this.system,
    required this.score,
    required this.isPersonalBest,
    this.journalNotice = false,
  });

  final Game game;
  final RetroSystem? system;
  final ScoreEntry score;
  final bool isPersonalBest;

  /// The game is linked to a Twin Galaxies track: say plainly that this is
  /// a personal journal entry, not a submitted or verified score.
  final bool journalNotice;

  static const Size size = Size(360, 450);

  @override
  Widget build(BuildContext context) {
    final sys = system;
    final details = [
      if (score.modeLabel != null) score.modeLabel!,
      if (score.difficultyLabel != null) score.difficultyLabel!,
    ].join(' · ');
    final date = DateTime.tryParse(score.achievedOn);
    final logo = MediaPaths.existingFile(sys?.customLogoPath);
    return MediaQuery(
      data: const MediaQueryData(textScaler: TextScaler.noScaling),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Image(
              image: AssetImage('assets/images/burl.jpg'),
              fit: BoxFit.cover,
            ),
            const ColoredBox(color: Color(0x55000000)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                children: [
                  const SizedBox(height: 34, child: AttractModeLogo()),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(color: Color(0x66F5F0DC), blurRadius: 16),
                        ],
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: cream, width: 1.5),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (sys != null) accentBar(sys.accentColors, height: 8),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                boxArtImage(
                                  game.boxArtPath,
                                  width: 78,
                                  height: 106,
                                  accent: sys?.accentColors,
                                  alignment: Alignment.topCenter,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        game.name,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontFamily: 'Righteous',
                                          fontSize: 21,
                                          height: 1.1,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      if (logo != null)
                                        SizedBox(
                                          height: 26,
                                          child: Image.file(
                                            logo,
                                            // Rendered at 3x for the share image.
                                            cacheHeight: 26 * 3,
                                            fit: BoxFit.contain,
                                            alignment: Alignment.centerLeft,
                                          ),
                                        )
                                      else if (sys != null)
                                        Text(
                                          sys.name.toUpperCase(),
                                          maxLines: 2,
                                          style: const TextStyle(
                                            fontFamily: 'Righteous',
                                            fontSize: 11,
                                            letterSpacing: 1,
                                            color: Colors.white60,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Text(
                            isPersonalBest ? 'PERSONAL BEST' : 'HIGH SCORE',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'EightBitAtari',
                              fontSize: 13,
                              letterSpacing: 2,
                              color: neonBlue,
                              shadows: [Shadow(color: neonBlue, blurRadius: 8)],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: FittedBox(
                              child: Text(
                                NumberFormat('#,##0').format(score.score),
                                style: const TextStyle(
                                  fontFamily: 'Righteous',
                                  fontSize: 58,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(color: neonBlue, blurRadius: 18),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (details.isNotEmpty)
                            Text(
                              details,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white70,
                              ),
                            ),
                          const Spacer(),
                          if (journalNotice)
                            const Padding(
                              key: ValueKey('share-journal-notice'),
                              padding: EdgeInsets.fromLTRB(14, 0, 14, 6),
                              child: Text(
                                tgJournalNotice,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  height: 1.25,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          if (date != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                DateFormat.yMMMMd().format(date),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white54,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: 'Your scores, '),
                        TextSpan(
                          text: 'attractively',
                          style: TextStyle(color: AttractModeLogo.electricBlue),
                        ),
                        TextSpan(text: ' logged.'),
                      ]),
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontFamily: 'EightBitAtari',
                        fontSize: 10,
                        color: Colors.white,
                        shadows: [Shadow(color: Colors.black, blurRadius: 4)],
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
