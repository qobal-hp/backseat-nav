import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../packs/persona.dart';

/// RevenueCat public SDK keys, passed with --dart-define. They are public
/// keys (safe in the app), but kept out of the repository anyway.
const _rcAppleKey = String.fromEnvironment('RC_APPLE_KEY');
const _rcGoogleKey = String.fromEnvironment('RC_GOOGLE_KEY');

/// Entitlement in RevenueCat that the monthly subscription unlocks.
const voicesEntitlement = 'voices';

/// Subscriptions and one-time pack purchases, through RevenueCat.
///
/// Pricing: Standard and Harley Grandpa are free; other voices come with the
/// $2.99/month subscription; seasonal packs ($0.99) are bought once and are
/// not part of the subscription.
class Store extends ChangeNotifier {
  bool _ready = false;
  bool subscribed = false;
  Set<String> owned = {};
  String? subscriptionPrice;
  final Map<String, String> productPrices = {};

  bool get available => _ready;

  String get _key => Platform.isIOS ? _rcAppleKey : _rcGoogleKey;

  bool _configured = false;

  /// Google Play reviewers must reach paid content but cannot buy it, so
  /// Android takes a reviewer code (given only in the Play Console's
  /// app-access notes). Never on iOS: Apple forbids unlocking by code.
  static const _reviewCode = 'BACKSEAT-REVIEW-2026';
  static const _reviewKey = 'review_unlock_v1';
  bool _reviewUnlocked = false;
  bool get reviewCodeSupported => Platform.isAndroid;

  Future<bool> redeemReviewCode(String code) async {
    if (!reviewCodeSupported ||
        code.trim().toUpperCase() != _reviewCode) {
      return false;
    }
    _reviewUnlocked = true;
    subscribed = true;
    (await SharedPreferences.getInstance()).setBool(_reviewKey, true);
    notifyListeners();
    return true;
  }

  /// Product id of the monthly subscription in App Store Connect / Play.
  static const plusProductId = 'backseat_plus_monthly';

  Future<void> init() async {
    if (reviewCodeSupported && !_reviewUnlocked) {
      _reviewUnlocked =
          (await SharedPreferences.getInstance()).getBool(_reviewKey) ?? false;
      if (_reviewUnlocked) {
        subscribed = true;
        notifyListeners();
      }
    }
    if (_key.isEmpty) return; // store not configured in this build
    try {
      if (!_configured) {
        await Purchases.configure(PurchasesConfiguration(_key));
        Purchases.addCustomerInfoUpdateListener(_apply);
        _configured = true;
      }
      // Configured is enough to buy; a slow or failed network call below must
      // not leave the purchase button disabled.
      _ready = true;
      notifyListeners();
      _apply(await Purchases.getCustomerInfo());
      await _loadPrices();
    } catch (e) {
      debugPrint('Store init failed: $e');
    }
    notifyListeners();
  }

  /// Called when the purchase screen opens: retries setup and prices if the
  /// launch-time attempt failed (offline at launch, slow sandbox).
  Future<void> refresh() async {
    if (!_ready || subscriptionPrice == null) await init();
  }

  bool canUse(Persona p) {
    switch (p.access) {
      case Access.free:
        return true;
      case Access.subscription:
        return subscribed;
      case Access.limited:
        return owned.contains(p.productId);
    }
  }

  void _apply(CustomerInfo info) {
    subscribed = _reviewUnlocked ||
        info.entitlements.active.containsKey(voicesEntitlement);
    owned = info.allPurchasedProductIdentifiers.toSet();
    notifyListeners();
  }

  Future<void> _loadPrices() async {
    subscriptionPrice = (await _plusProduct())?.priceString;
    final ids = [
      for (final p in personas)
        if (p.productId != null) p.productId!,
    ];
    if (ids.isNotEmpty) {
      final products = await Purchases.getProducts(ids,
          productCategory: ProductCategory.nonSubscription);
      for (final pr in products) {
        productPrices[pr.identifier] = pr.priceString;
      }
    }
  }

  /// Starts the monthly subscription. Returns false if the user cancelled.
  Future<bool> subscribe() async {
    if (!_ready) await init();
    final product = await _plusProduct();
    if (product == null) {
      throw const StoreException(
          "Couldn't reach the App Store. Check your connection and try again.");
    }
    return _guard(() async =>
        _apply((await Purchases.purchaseStoreProduct(product)).customerInfo));
  }

  /// The monthly subscription product: from the current RevenueCat offering,
  /// or straight from the store if the offering didn't load.
  Future<StoreProduct?> _plusProduct() async {
    try {
      final pkg = (await Purchases.getOfferings()).current?.availablePackages.firstOrNull;
      if (pkg != null) return pkg.storeProduct;
    } catch (e) {
      debugPrint('Offerings failed: $e');
    }
    final products = await Purchases.getProducts([plusProductId],
        productCategory: ProductCategory.subscription);
    return products.firstOrNull;
  }

  /// Buys a limited pack once. Returns false if the user cancelled.
  Future<bool> buy(Persona p) async {
    final id = p.productId;
    if (id == null) return false;
    final products = await Purchases.getProducts([id],
        productCategory: ProductCategory.nonSubscription);
    if (products.isEmpty) throw const StoreException('This pack is not on sale right now.');
    return _guard(() async =>
        _apply((await Purchases.purchaseStoreProduct(products.first)).customerInfo));
  }

  Future<void> restore() async => _apply(await Purchases.restorePurchases());

  Future<bool> _guard(Future<void> Function() run) async {
    try {
      await run();
      return true;
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      throw StoreException(e.message ?? 'Purchase failed.');
    }
  }
}

class StoreException implements Exception {
  const StoreException(this.message);
  final String message;

  @override
  String toString() => message;
}
