import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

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

  Future<void> init() async {
    if (_key.isEmpty) return; // store not configured in this build
    try {
      await Purchases.configure(PurchasesConfiguration(_key));
      Purchases.addCustomerInfoUpdateListener(_apply);
      _apply(await Purchases.getCustomerInfo());
      _ready = true;
      await _loadPrices();
    } catch (e) {
      debugPrint('Store init failed: $e');
    }
    notifyListeners();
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
    subscribed = info.entitlements.active.containsKey(voicesEntitlement);
    owned = info.allPurchasedProductIdentifiers.toSet();
    notifyListeners();
  }

  Future<void> _loadPrices() async {
    final offering = (await Purchases.getOfferings()).current;
    final monthly = offering?.availablePackages.firstOrNull;
    subscriptionPrice = monthly?.storeProduct.priceString;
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
    final offering = (await Purchases.getOfferings()).current;
    final pkg = offering?.availablePackages.firstOrNull;
    if (pkg == null) throw const StoreException('Subscription is not available yet.');
    return _guard(() async => _apply((await Purchases.purchasePackage(pkg)).customerInfo));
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
