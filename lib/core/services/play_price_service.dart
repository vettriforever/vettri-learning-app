import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';

/// A price the admin can choose: a `course_tier_<amount>` product that exists
/// in Play Console, with the price Google Play reports for it.
class PlayPriceOption {
  final int amount; // from the product id
  final String productId;
  final String playPrice; // formatted by Play, e.g. "₹99.00"
  final double rawPrice;
  final String currencyCode;

  const PlayPriceOption({
    required this.amount,
    required this.productId,
    required this.playPrice,
    required this.rawPrice,
    required this.currencyCode,
  });

  /// The Console price differs from the amount in the id — users would be
  /// charged [playPrice], not ₹[amount].
  bool get priceMismatch =>
      currencyCode == 'INR' && rawPrice.round() != amount;
}

class PlayPriceException implements Exception {
  final String message;
  const PlayPriceException(this.message);
  @override
  String toString() => message;
}

/// Looks up which tier products exist in Play Console, cheapest first.
Future<List<PlayPriceOption>> fetchPlayPriceOptions() async {
  final iap = InAppPurchase.instance;
  if (!await iap.isAvailable()) {
    throw const PlayPriceException(
        'Google Play Billing is not available on this device. Use a phone '
        'with the Play Store, signed in with a Play Console tester account.');
  }

  // Query in small batches; Play handles a few dozen ids per call best.
  final ids = kCandidateTierAmounts.map(tierProductId).toList();
  const batch = 20;
  final responses = await Future.wait([
    for (var i = 0; i < ids.length; i += batch)
      iap.queryProductDetails(
          ids.sublist(i, i + batch > ids.length ? ids.length : i + batch)
              .toSet()),
  ]);

  final byId = <String, PlayPriceOption>{};
  for (final r in responses) {
    if (r.error != null && r.productDetails.isEmpty) {
      throw PlayPriceException(
          'Google Play could not load products: ${r.error!.message}');
    }
    for (final p in r.productDetails) {
      final amount =
          int.tryParse(p.id.substring(kTierProductPrefix.length)) ?? 0;
      if (amount <= 0) continue;
      byId[p.id] = PlayPriceOption(
        amount: amount,
        productId: p.id,
        playPrice: p.price,
        rawPrice: p.rawPrice,
        currencyCode: p.currencyCode,
      );
    }
  }
  return byId.values.toList()..sort((a, b) => a.amount.compareTo(b.amount));
}

/// Cached for the session; `ref.invalidate` it to re-check Play Console.
final playPriceOptionsProvider =
    FutureProvider<List<PlayPriceOption>>((ref) => fetchPlayPriceOptions());
