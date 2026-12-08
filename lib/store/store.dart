import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../packs/persona.dart';

/// What the driver has paid for.
///
/// - Backseat Pro: US$2.99 a month (RevenueCat entitlement `pro`) unlocks
///   every regular voice.
/// - Limited (seasonal) packs: US$0.99 each, bought once, kept forever.
///   They are NOT part of Pro.
///
/// The RevenueCat keys come from --dart-define (RC_IOS_KEY / RC_ANDROID_KEY).
/// A build without a key is a test build: every voice is unlocked so the
/// voices can be tried before the stores are set up.
class Store {
  static const _iosKey = String.fromEnvironment('RC_IOS_KEY');
  static const _androidKey = String.fromEnvironment('RC_ANDROID_KEY');
  static const entitlement = 'pro';

  bool get testMode => _key.isEmpty;
  String get _key => Platform.isIOS ? _iosKey : _androidKey;

  /// True while Pro is active.
  final ValueNotifier<bool> pro = ValueNotifier(false);

  /// Product ids of limited packs the driver owns.
  final ValueNotifier<Set<String>> owned = ValueNotifier(const {});

  /// Store-localized prices, filled from the stores (never hard-coded).
  String? proPrice;
  Package? _proPackage;
  final Map<String, StoreProduct> _packProducts = {};

  Future<void> init() async {
    if (testMode) {
      debugPrint('Store: no RevenueCat key, all voices unlocked (test build)');
      return;
    }
    try {
      await Purchases.configure(PurchasesConfiguration(_key));
      Purchases.addCustomerInfoUpdateListener(_apply);
      _apply(await Purchases.getCustomerInfo());
      await _loadProducts();
    } catch (e) {
      debugPrint('Store init failed: $e');
    }
  }

  Future<void> _loadProducts() async {
    try {
      final offering = (await Purchases.getOfferings()).current;
      _proPackage = offering?.monthly ?? offering?.availablePackages.firstOrNull;
      proPrice = _proPackage?.storeProduct.priceString;
      final ids = personas
          .where((p) => p.productId != null)
          .map((p) => p.productId!)
          .toList();
      if (ids.isNotEmpty) {
        final products = await Purchases.getProducts(ids,
            productCategory: ProductCategory.nonSubscription);
        for (final p in products) {
          _packProducts[p.identifier] = p;
        }
      }
    } catch (e) {
      debugPrint('Store products failed: $e');
    }
  }

  void _apply(CustomerInfo info) {
    pro.value = info.entitlements.active.containsKey(entitlement);
    owned.value = info.allPurchasedProductIdentifiers.toSet();
  }

  /// Price to show for a limited pack, from the store.
  String? packPrice(Persona p) =>
      p.productId == null ? null : _packProducts[p.productId]?.priceString;

  bool canUse(Persona p) {
    if (testMode) return true;
    switch (p.access) {
      case Access.free:
        return true;
      case Access.pro:
        return pro.value;
      case Access.limited:
        return owned.value.contains(p.productId);
    }
  }

  /// Returns true when Pro is active afterwards. Throws on store errors other
  /// than the driver cancelling.
  Future<bool> buyPro() async {
    if (testMode) return true;
    if (_proPackage == null) await _loadProducts();
    final pkg = _proPackage;
    if (pkg == null) throw StateError('Pro is not available right now.');
    try {
      final r = await Purchases.purchasePackage(pkg);
      _apply(r.customerInfo);
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return pro.value;
      }
      rethrow;
    }
    return pro.value || await _settle(() => pro.value);
  }

  /// Buys one limited pack. Returns true when it is owned afterwards.
  Future<bool> buyPack(Persona p) async {
    if (testMode) return true;
    final id = p.productId;
    if (id == null) return canUse(p);
    if (!_packProducts.containsKey(id)) await _loadProducts();
    final product = _packProducts[id];
    if (product == null) throw StateError('${p.name} is not on sale right now.');
    try {
      final r = await Purchases.purchaseStoreProduct(product);
      _apply(r.customerInfo);
    } on PlatformException catch (e) {
      if (PurchasesErrorHelper.getErrorCode(e) ==
          PurchasesErrorCode.purchaseCancelledError) {
        return canUse(p);
      }
      rethrow;
    }
    return canUse(p) || await _settle(() => canUse(p));
  }

  Future<void> restore() async {
    if (testMode) return;
    _apply(await Purchases.restorePurchases());
  }

  /// The store can confirm a purchase a moment after it returns; check again
  /// for a few seconds before giving up.
  Future<bool> _settle(bool Function() done) async {
    for (var i = 0; i < 5 && !done(); i++) {
      await Future.delayed(const Duration(milliseconds: 1500));
      try {
        _apply(await Purchases.getCustomerInfo());
      } catch (_) {}
    }
    return done();
  }
}
