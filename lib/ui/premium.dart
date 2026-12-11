import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../services/entitlement_service.dart';
import '../services/plan_limits.dart';
import '../store.dart';
import 'logo.dart';

const Color neonBlue = Color(0xFF7FE3FF);
const Color cream = Color(0xFFF5F0DC);

/// What a free user tried to use.
enum PremiumFeature {
  systems,
  games,
  boxArt,
  screenshots,
  stats,
  shareCard,
  customLogo,
  cloudBackup,
  requestSystem,
  gameRooms,
  twinGalaxies,
}

extension PremiumFeatureText on PremiumFeature {
  IconData get icon => switch (this) {
        PremiumFeature.systems => Icons.videogame_asset,
        PremiumFeature.games => Icons.grid_view,
        PremiumFeature.boxArt => Icons.cloud_download,
        PremiumFeature.screenshots => Icons.photo_camera,
        PremiumFeature.stats => Icons.show_chart,
        PremiumFeature.shareCard => Icons.ios_share,
        PremiumFeature.customLogo => Icons.style,
        PremiumFeature.cloudBackup => Icons.cloud_sync,
        PremiumFeature.requestSystem => Icons.add_box,
        PremiumFeature.gameRooms => Icons.weekend_outlined,
        PremiumFeature.twinGalaxies => Icons.rule,
      };

  String get title => switch (this) {
        PremiumFeature.systems => 'Add every system you play',
        PremiumFeature.games => "You've logged ${FreePlan.maxGames} games",
        PremiumFeature.boxArt => 'Fetch box art in one tap',
        PremiumFeature.screenshots => 'Attach proof to your scores',
        PremiumFeature.stats => 'See your score history',
        PremiumFeature.shareCard => 'Share your high scores',
        PremiumFeature.customLogo => 'Make the cards yours',
        PremiumFeature.cloudBackup => 'Back up automatically',
        PremiumFeature.requestSystem => 'Missing a system?',
        PremiumFeature.gameRooms => 'Unlock Game Rooms',
        PremiumFeature.twinGalaxies => 'Know the record rules',
      };

  String get body => switch (this) {
        PremiumFeature.systems =>
          'The free plan keeps one system. Premium unlocks all of them, '
              'with unlimited games.',
        PremiumFeature.games =>
          "That's the free plan's limit. Premium logs unlimited games on "
              'every system.',
        PremiumFeature.boxArt =>
          'Premium finds the box art for a game by name and saves it to '
              'your journal.',
        PremiumFeature.screenshots =>
          'Premium adds a photo or screenshot to each score, kept privately '
              'in the app.',
        PremiumFeature.stats =>
          'Premium charts every score you log, so you can watch your best '
              'climb over time.',
        PremiumFeature.shareCard =>
          'Premium turns any score into a styled card to post or send.',
        PremiumFeature.customLogo =>
          'Premium lets you put your own logo on any system card.',
        PremiumFeature.cloudBackup =>
          'Premium backs your journal up to your own Google Drive whenever '
              'it changes.',
        PremiumFeature.requestSystem =>
          'Premium members can request a system the app doesn\'t have yet, '
              'and we\'ll look at adding it.',
        PremiumFeature.gameRooms =>
          'Create and join rooms with friends, share the scores you pick '
              'with the whole room, and get pinged when someone beats you. '
              'Everyone in a room needs Premium.',
        PremiumFeature.twinGalaxies =>
          "Premium links a game to its Twin Galaxies track and shows the "
              "track's current public rules.",
      };
}

/// Shows the upgrade sheet for [feature] when the user isn't premium.
/// Returns true if premium is active (already, or after upgrading).
Future<bool> requirePremium(
  BuildContext context,
  AppStore store,
  PremiumFeature feature,
) async {
  if (store.isPremium) return true;
  await showUpgradePrompt(context, store, feature);
  return store.isPremium;
}

PremiumFeature featureForBlock(LimitBlock block) =>
    block == LimitBlock.gameLimit ? PremiumFeature.games : PremiumFeature.systems;

/// A short sheet explaining what [feature] needs, with a way to the paywall.
Future<void> showUpgradePrompt(
  BuildContext context,
  AppStore store,
  PremiumFeature feature,
) async {
  final open = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.black,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      side: BorderSide(color: cream, width: 1.5),
    ),
    builder: (ctx) => UpgradePromptSheet(store: store, feature: feature),
  );
  if (open == true && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PaywallScreen(store: store, highlight: feature),
      ),
    );
  }
}

class UpgradePromptSheet extends StatelessWidget {
  const UpgradePromptSheet({
    super.key,
    required this.store,
    required this.feature,
  });

  final AppStore store;
  final PremiumFeature feature;

  @override
  Widget build(BuildContext context) {
    final e = store.entitlements;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            NeonIcon(feature.icon, size: 40),
            const SizedBox(height: 14),
            Text(
              feature.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Righteous',
                fontSize: 24,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              feature.body,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Colors.white70),
            ),
            const SizedBox(height: 18),
            const PremiumTag(color: neonBlue),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: NeonButton(
                label: e.trialAvailable
                    ? 'Try Premium free for ${EntitlementService.trialDays} days'
                    : 'See Premium',
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text(
                'Not now',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The full Premium screen: what it unlocks, the price and the trial.
class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key, required this.store, this.highlight});

  final AppStore store;
  final PremiumFeature? highlight;

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  bool _busy = false;

  /// Free vs Premium, side by side. A null feature is in both plans.
  static const List<_Row> _rows = [
    _Row(PremiumFeature.systems, 'Systems', free: '1', premium: 'All'),
    _Row(PremiumFeature.games, 'Games', free: '${FreePlan.maxGames}', premium: 'Unlimited'),
    _Row(null, 'Scores, modes and difficulty'),
    _Row(null, 'Box art from your photos'),
    _Row(null, 'Backup file on your phone'),
    _Row(PremiumFeature.boxArt, 'Box art fetch'),
    _Row(PremiumFeature.screenshots, 'Screenshots on scores',
        sub: 'Proof, for the haters'),
    _Row(PremiumFeature.stats, 'Score history charts'),
    _Row(PremiumFeature.shareCard, 'Share cards'),
    _Row(PremiumFeature.customLogo, 'Your own system logos'),
    _Row(PremiumFeature.cloudBackup, 'Automatic Google Drive backup',
        sub: 'Persist your data across devices'),
    _Row(PremiumFeature.twinGalaxies, 'Twin Galaxies track rules'),
    _Row(PremiumFeature.requestSystem, 'Request a new system'),
  ];

  Future<void> _buy() async {
    setState(() => _busy = true);
    final e = widget.store.entitlements;
    final ok = await e.purchasePremium();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.status == PlanStatus.trial
                ? 'Premium unlocked. Your free trial runs until '
                    '${DateFormat.yMMMd().format(e.subscription.expiresAt!)}.'
                : 'Premium unlocked. Thanks for your support!',
          ),
        ),
      );
    } else if (e.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Purchase failed: ${e.lastError}')),
      );
    }
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    final e = widget.store.entitlements;
    final ok = await e.restorePurchases();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Premium restored.'
              : e.lastError ?? 'No Premium subscription found for this account.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.store.entitlements;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Premium'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const Image(
            image: AssetImage('assets/images/burl.jpg'),
            fit: BoxFit.cover,
          ),
          const ColoredBox(color: Color(0x66000000)),
          ListenableBuilder(
            listenable: e,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                const SizedBox(
                  height: 64,
                  child: AttractModeLogo(),
                ),
                const SizedBox(height: 14),
                const Center(child: InsertCoin()),
                const SizedBox(height: 16),
                _Panel(
                  child: _ComparisonTable(
                    rows: _rows,
                    highlight: widget.highlight,
                  ),
                ),
                const SizedBox(height: 16),
                if (e.isPremium)
                  _StatusPanel(subscription: e.subscription)
                else ...[
                  Text(
                    e.trialAvailable
                        ? '${EntitlementService.trialDays} days free, then ${e.priceLabel}'
                        : e.priceLabel,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Righteous',
                      fontSize: 22,
                      color: Colors.white,
                      shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                    ),
                  ),
                  const SizedBox(height: 12),
                  NeonButton(
                    label: e.trialAvailable
                        ? 'Start free trial'
                        : 'Subscribe for ${e.priceLabel}',
                    busy: _busy,
                    onPressed: _buy,
                  ),
                ],
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _busy ? null : _restore,
                  child: const Text(
                    'Restore purchases',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  e.isTestStore
                      ? 'Beta test store: purchases are simulated and you are '
                          'never charged.'
                      : 'Renews yearly. Cancel anytime in Google Play. '
                          'Cancel during the trial and you pay nothing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: e.isTestStore ? neonBlue : Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Everything you log stays yours, even if Premium ends.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.subscription});

  final Subscription subscription;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        children: [
          const NeonIcon(Icons.verified, size: 34),
          const SizedBox(height: 8),
          Text(
            premiumStatusTitle(subscription),
            style: const TextStyle(
              fontFamily: 'Righteous',
              fontSize: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            premiumStatusDetail(subscription),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

String premiumStatusTitle(Subscription s) => switch (s.status) {
      PlanStatus.free => 'Free plan',
      PlanStatus.trial => 'Premium free trial',
      PlanStatus.premium => 'Premium',
    };

String premiumStatusDetail(Subscription s) {
  if (s.status == PlanStatus.free) {
    return '1 system and up to ${FreePlan.maxGames} games.';
  }
  final date = s.expiresAt == null
      ? null
      : DateFormat.yMMMd().format(s.expiresAt!);
  if (date == null) return 'Active.';
  if (!s.willRenew) return 'Ends $date. Auto-renew is off.';
  return s.status == PlanStatus.trial
      ? 'Trial ends $date, then renews yearly.'
      : 'Renews $date.';
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cream, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x55F5F0DC), blurRadius: 16)],
      ),
      child: child,
    );
  }
}

class _Row {
  const _Row(this.feature, this.label, {this.sub, this.free, this.premium});

  final PremiumFeature? feature;
  final String label;
  final String? sub;

  /// Text for the Free / Premium cells; otherwise a check or a dash.
  final String? free;
  final String? premium;
}

class _ComparisonTable extends StatelessWidget {
  const _ComparisonTable({required this.rows, this.highlight});

  final List<_Row> rows;
  final PremiumFeature? highlight;

  static const double _freeCol = 58;
  static const double _premiumCol = 88;

  @override
  Widget build(BuildContext context) {
    Widget head(String t, Color c, double w) => SizedBox(
          width: w,
          child: Text(
            t,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'EightBitAtari',
              fontSize: 9,
              color: c,
              shadows: c == neonBlue
                  ? const [Shadow(color: neonBlue, blurRadius: 6)]
                  : null,
            ),
          ),
        );
    Widget cell(String? text, bool included, bool premiumCol) => SizedBox(
          width: premiumCol ? _premiumCol : _freeCol,
          child: Center(
            child: text != null
                ? Text(
                    text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Righteous',
                      fontSize: 14,
                      color: premiumCol ? neonBlue : Colors.white70,
                    ),
                  )
                : included
                    ? (premiumCol
                        ? const NeonIcon(Icons.check_circle, size: 20)
                        : const Icon(
                            Icons.check_circle_outline,
                            size: 20,
                            color: Colors.white60,
                          ))
                    : const Text(
                        '–',
                        style: TextStyle(fontSize: 16, color: Colors.white30),
                      ),
          ),
        );
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              const Expanded(child: SizedBox()),
              head('FREE', Colors.white60, _freeCol),
              head('PREMIUM', neonBlue, _premiumCol),
            ],
          ),
        ),
        for (final r in rows)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: r.feature != null && r.feature == highlight
                  ? neonBlue.withValues(alpha: 0.12)
                  : null,
              border: r.feature != null && r.feature == highlight
                  ? Border.all(color: neonBlue.withValues(alpha: 0.7))
                  : const Border(
                      top: BorderSide(color: Colors.white10),
                    ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.label,
                        style: const TextStyle(
                          fontFamily: 'Righteous',
                          fontSize: 14.5,
                          color: Colors.white,
                        ),
                      ),
                      if (r.sub != null)
                        Text(
                          r.sub!,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.white54,
                          ),
                        ),
                    ],
                  ),
                ),
                cell(r.free, r.feature == null, false),
                cell(r.premium, true, true),
              ],
            ),
          ),
      ],
    );
  }
}

/// "INSERT COIN" in the Atari font, blinking slowly like an arcade cabinet.
class InsertCoin extends StatefulWidget {
  const InsertCoin({super.key});

  @override
  State<InsertCoin> createState() => _InsertCoinState();
}

class _InsertCoinState extends State<InsertCoin>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: const Text(
        'INSERT COIN',
        style: TextStyle(
          fontFamily: 'EightBitAtari',
          fontSize: 18,
          letterSpacing: 2,
          color: neonBlue,
          shadows: [Shadow(color: neonBlue, blurRadius: 10)],
        ),
      ),
    );
  }
}

/// An icon in electric blue with a soft glow.
class NeonIcon extends StatelessWidget {
  const NeonIcon(this.icon, {super.key, this.size = 24, this.color = neonBlue});

  final IconData icon;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Icon(
        icon,
        size: size,
        color: color,
        shadows: [Shadow(color: color.withValues(alpha: 0.8), blurRadius: 10)],
      );
}

/// The electric-blue call-to-action button.
class NeonButton extends StatelessWidget {
  const NeonButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: neonBlue.withValues(alpha: 0.55), blurRadius: 14),
        ],
      ),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: neonBlue,
          foregroundColor: Colors.black,
          minimumSize: const Size.fromHeight(52),
          textStyle: const TextStyle(fontFamily: 'Righteous', fontSize: 18),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : Text(label),
      ),
    );
  }
}

/// A small "PREMIUM" pill.
class PremiumTag extends StatelessWidget {
  const PremiumTag({super.key, this.small = false, this.color});

  final bool small;

  /// Defaults to electric blue on dark themes, a deeper blue on light ones.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ??
        (Theme.of(context).brightness == Brightness.dark
            ? neonBlue
            : const Color(0xFF007C99));
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small ? 6 : 10,
        vertical: small ? 1 : 3,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c),
      ),
      child: Text(
        'PREMIUM',
        style: TextStyle(
          fontFamily: 'Righteous',
          fontSize: small ? 9 : 11,
          letterSpacing: 1.5,
          color: c,
        ),
      ),
    );
  }
}
