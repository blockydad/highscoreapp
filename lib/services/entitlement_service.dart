import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'prefs.dart';

/// Where a user stands: free, in the 7-day free trial, or subscribed.
enum PlanStatus { free, trial, premium }

class Subscription {
  const Subscription({
    this.status = PlanStatus.free,
    this.expiresAt,
    this.willRenew = false,
  });

  static const Subscription free = Subscription();

  final PlanStatus status;

  /// When the trial or the current paid year ends.
  final DateTime? expiresAt;

  /// False once the user has cancelled: premium then ends at [expiresAt].
  final bool willRenew;

  bool get isPremium => status != PlanStatus.free;
}

/// Thrown when the user backs out of the store's purchase sheet.
class PurchaseCancelled implements Exception {
  const PurchaseCancelled();
}

/// The store that sells the subscription: Google Play (through RevenueCat)
/// once billing is set up, or the built-in beta test store until then.
abstract class StoreBackend {
  /// True for the beta test store, which never charges anyone.
  bool get isTestStore;

  Future<Subscription> load();

  /// Starts the free trial (or, if it was used up, the paid year).
  Future<Subscription> purchase();

  Future<Subscription> restore();

  /// For example "$4.99/year".
  Future<String> priceLabel();

  /// Whether a purchase now starts with the 7-day free trial.
  Future<bool> trialAvailable();

  /// Called whenever the store reports a change on its own (renewals,
  /// refunds, purchases made on another device).
  void listen(VoidCallback onChange) {}
}

class EntitlementService extends ChangeNotifier {
  EntitlementService({StoreBackend? backend, Prefs? prefs})
      : backend = backend ?? _defaultBackend(prefs ?? DevicePrefs());

  static const String entitlementId = 'premium';
  static const int trialDays = 7;
  static const String fallbackPrice = '\$4.99/year';

  final StoreBackend backend;

  Subscription _sub = Subscription.free;
  String _price = fallbackPrice;
  bool _trialAvailable = true;
  bool _initialized = false;
  String? lastError;

  Subscription get subscription => _sub;
  PlanStatus get status => _sub.status;
  bool get isPremium => _sub.isPremium;
  bool get isInitialized => _initialized;
  bool get isTestStore => backend.isTestStore;
  String get priceLabel => _price;
  bool get trialAvailable => _trialAvailable;

  static StoreBackend _defaultBackend(Prefs prefs) {
    if (kIsWeb) return BetaTestStore(prefs);
    final key = Platform.isIOS
        ? const String.fromEnvironment('RC_IOS_API_KEY')
        : const String.fromEnvironment('RC_ANDROID_API_KEY');
    return key.isEmpty ? BetaTestStore(prefs) : RevenueCatStore(key);
  }

  Future<void> init() async {
    if (_initialized) return;
    try {
      backend.listen(refresh);
      _sub = await backend.load();
      _price = await backend.priceLabel();
      _trialAvailable = await backend.trialAvailable();
    } catch (e) {
      lastError = e.toString();
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      _sub = await backend.load();
      _trialAvailable = await backend.trialAvailable();
      notifyListeners();
    } catch (e) {
      lastError = e.toString();
    }
  }

  /// Returns true when premium is active afterwards. A cancelled purchase
  /// returns false with no [lastError].
  Future<bool> purchasePremium() async {
    lastError = null;
    try {
      _sub = await backend.purchase();
      _trialAvailable = await backend.trialAvailable();
      notifyListeners();
      return _sub.isPremium;
    } on PurchaseCancelled {
      return false;
    } catch (e) {
      lastError = e.toString();
      return false;
    }
  }

  Future<bool> restorePurchases() async {
    lastError = null;
    try {
      _sub = await backend.restore();
      notifyListeners();
      return _sub.isPremium;
    } catch (e) {
      lastError = e.toString();
      return false;
    }
  }

  /// Applies a change made through the beta store's test tools.
  Future<void> applyTestChange(
    Future<void> Function(BetaTestStore store) change,
  ) async {
    final b = backend;
    if (b is! BetaTestStore) return;
    await change(b);
    await refresh();
  }
}

/// A stand-in store for beta builds: same flow as the real one (a 7-day
/// free trial that rolls into a $4.99 year), but nothing is ever charged.
/// State lives in the app's preferences. Its test tools in Settings let a
/// tester end the trial, cancel, lapse or start over.
class BetaTestStore extends StoreBackend {
  BetaTestStore(this.prefs, {DateTime Function()? clock})
      : _now = clock ?? DateTime.now;

  final Prefs prefs;
  final DateTime Function() _now;

  static const String _key = 'beta_test_store';
  static const Duration trial = Duration(days: EntitlementService.trialDays);
  static const Duration year = Duration(days: 365);

  @override
  bool get isTestStore => true;

  Future<Map<String, Object?>> _read() async {
    final raw = await prefs.getString(_key);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } catch (_) {
      return {};
    }
  }

  Future<void> _write(Map<String, Object?> s) =>
      prefs.setString(_key, jsonEncode(s));

  @override
  Future<Subscription> load() async {
    final s = await _read();
    final expiresRaw = s['expiresAt'] as String?;
    if (expiresRaw == null) return Subscription.free;
    var expires = DateTime.parse(expiresRaw);
    var phase = s['phase'] as String? ?? 'trial';
    final willRenew = s['willRenew'] as bool? ?? true;
    final now = _now();
    if (!now.isBefore(expires)) {
      if (!willRenew) return Subscription.free;
      // Auto-renew: the trial becomes a paid year, and each year renews.
      while (!now.isBefore(expires)) {
        expires = expires.add(year);
      }
      phase = 'paid';
      s['expiresAt'] = expires.toIso8601String();
      s['phase'] = phase;
      await _write(s);
    }
    return Subscription(
      status: phase == 'trial' ? PlanStatus.trial : PlanStatus.premium,
      expiresAt: expires,
      willRenew: willRenew,
    );
  }

  @override
  Future<Subscription> purchase() async {
    final current = await load();
    if (current.isPremium) {
      // Already subscribed: buying again just turns auto-renew back on.
      final s = await _read();
      s['willRenew'] = true;
      await _write(s);
      return load();
    }
    final s = await _read();
    final trialUsed = s['trialUsed'] as bool? ?? false;
    final now = _now();
    await _write({
      'trialUsed': true,
      'phase': trialUsed ? 'paid' : 'trial',
      'expiresAt': now.add(trialUsed ? year : trial).toIso8601String(),
      'willRenew': true,
    });
    return load();
  }

  @override
  Future<Subscription> restore() => load();

  @override
  Future<String> priceLabel() async => EntitlementService.fallbackPrice;

  @override
  Future<bool> trialAvailable() async =>
      !((await _read())['trialUsed'] as bool? ?? false);

  // Test tools.

  /// Jumps to the end of the trial (or the paid year): it renews if
  /// auto-renew is on, otherwise premium lapses.
  Future<void> skipToEndOfPeriod() async {
    final s = await _read();
    if (s['expiresAt'] == null) return;
    s['expiresAt'] = _now().subtract(const Duration(seconds: 1)).toIso8601String();
    await _write(s);
  }

  Future<void> setAutoRenew(bool on) async {
    final s = await _read();
    if (s['expiresAt'] == null) return;
    s['willRenew'] = on;
    await _write(s);
  }

  /// Back to a brand-new user: free, with the trial available again.
  Future<void> reset() => prefs.setString(_key, null);
}

/// The real store: Google Play / App Store billing through RevenueCat. Used
/// when the build has a RevenueCat API key.
class RevenueCatStore extends StoreBackend {
  RevenueCatStore(this.apiKey);

  final String apiKey;
  bool _configured = false;
  Package? _package;

  @override
  bool get isTestStore => false;

  Future<void> _configure() async {
    if (_configured) return;
    await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.warn);
    await Purchases.configure(PurchasesConfiguration(apiKey));
    _configured = true;
  }

  @override
  void listen(VoidCallback onChange) {
    _configure().then(
      (_) => Purchases.addCustomerInfoUpdateListener((_) => onChange()),
    );
  }

  static Subscription _fromInfo(CustomerInfo info) {
    final e = info.entitlements.active[EntitlementService.entitlementId];
    if (e == null) return Subscription.free;
    return Subscription(
      status: e.periodType == PeriodType.trial
          ? PlanStatus.trial
          : PlanStatus.premium,
      expiresAt: e.expirationDate == null
          ? null
          : DateTime.tryParse(e.expirationDate!)?.toLocal(),
      willRenew: e.willRenew,
    );
  }

  Future<Package?> _annual() async {
    if (_package != null) return _package;
    await _configure();
    final current = (await Purchases.getOfferings()).current;
    if (current == null) return null;
    return _package = current.annual ??
        (current.availablePackages.isEmpty
            ? null
            : current.availablePackages.first);
  }

  @override
  Future<Subscription> load() async {
    await _configure();
    return _fromInfo(await Purchases.getCustomerInfo());
  }

  @override
  Future<Subscription> purchase() async {
    final package = await _annual();
    if (package == null) {
      throw StateError('The subscription is not available in the store yet.');
    }
    try {
      final result = await Purchases.purchase(PurchaseParams.package(package));
      return _fromInfo(result.customerInfo);
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        throw const PurchaseCancelled();
      }
      rethrow;
    }
  }

  @override
  Future<Subscription> restore() async {
    await _configure();
    return _fromInfo(await Purchases.restorePurchases());
  }

  @override
  Future<String> priceLabel() async {
    try {
      final p = await _annual();
      if (p != null) return '${p.storeProduct.priceString}/year';
    } catch (_) {}
    return EntitlementService.fallbackPrice;
  }

  @override
  Future<bool> trialAvailable() async {
    try {
      final p = await _annual();
      if (p == null) return false;
      // Google Play only offers the free phase to users who haven't used it.
      return p.storeProduct.defaultOption?.freePhase != null ||
          p.storeProduct.introductoryPrice?.price == 0;
    } catch (_) {
      return false;
    }
  }
}
