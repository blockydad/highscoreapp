import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

class EntitlementService extends ChangeNotifier {
  static const String entitlementId = 'premium';

  bool _isPremium = false;
  bool _initialized = false;

  bool get isPremium =>
      _isPremium ||
      (kDebugMode &&
          const bool.fromEnvironment('PREMIUM_DEBUG_UNLOCK', defaultValue: true));
  bool get isInitialized => _initialized;
  String? lastError;

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    final iosKey = const String.fromEnvironment('RC_IOS_API_KEY');
    final androidKey = const String.fromEnvironment('RC_ANDROID_API_KEY');
    final key = Platform.isIOS ? iosKey : androidKey;
    if (key.isEmpty) return;
    try {
      await Purchases.setLogLevel(LogLevel.info);
      await Purchases.configure(PurchasesConfiguration(key));
      Purchases.addCustomerInfoUpdateListener((_) => refresh());
      _initialized = true;
      await refresh();
    } catch (e) {
      lastError = e.toString();
    }
  }

  Future<void> refresh() async {
    if (!_initialized) return;
    try {
      final info = await Purchases.getCustomerInfo();
      _isPremium = info.entitlements.active.containsKey(entitlementId);
      notifyListeners();
    } catch (e) {
      lastError = e.toString();
    }
  }

  Future<Package?> annualPackage() async {
    if (!_initialized) return null;
    try {
      final offerings = await Purchases.getOfferings();
      final current = offerings.current;
      if (current == null) return null;
      return current.annual ??
          (current.availablePackages.isNotEmpty
              ? current.availablePackages.first
              : null);
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  Future<bool> purchasePremium() async {
    try {
      final package = await annualPackage();
      if (package == null) {
        lastError = 'No subscription package is available yet';
        return false;
      }
      await Purchases.purchasePackage(package);
      await refresh();
      return _isPremium;
    } catch (e) {
      lastError = e.toString();
      return false;
    }
  }

  Future<bool> restorePurchases() async {
    try {
      await Purchases.restorePurchases();
      await refresh();
      return _isPremium;
    } catch (e) {
      lastError = e.toString();
      return false;
    }
  }
}
