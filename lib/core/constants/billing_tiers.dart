/// Price tiers for paid courses / quizzes.
///
/// Google Play Billing can only charge **pre-created products with a fixed
/// price** (set in the Play Console), not an arbitrary amount from Firestore.
/// Every paid item therefore uses a consumable in-app product named
/// `course_tier_<amount>` (e.g. `course_tier_99` priced at ₹99). The admin
/// price picker asks Google Play which of those products exist and lists
/// them, so adding a price only needs a new product in the Console — see
/// [kCandidateTierAmounts] for the amounts it looks for.
class PriceTier {
  final int amount; // whole rupees (₹)
  final String productId; // Google Play product id (create in Play Console)
  const PriceTier(this.amount, this.productId);

  String get label => '₹$amount';
}

const kTierProductPrefix = 'course_tier_';

String tierProductId(int amount) => '$kTierProductPrefix$amount';

/// Amounts the price picker checks Play Console for. Google Play cannot list
/// an app's products, only look up known ids, so we probe the usual price
/// points: up to ₹1000 every amount ending in 0, 5 or 9; above that every
/// amount ending in 00 or 99, up to ₹10,000.
final List<int> kCandidateTierAmounts = [
  for (var n = 5; n <= 1000; n++)
    if (n % 5 == 0 || n % 10 == 9) n,
  for (var n = 1001; n <= 10000; n++)
    if (n % 100 == 0 || n % 100 == 99) n,
];

/// The tier for a stored price, or null if it isn't a whole, positive amount
/// (e.g. an old item saved before tiers existed).
PriceTier? tierForAmount(num price) {
  final p = price.round();
  if (p <= 0 || p != price) return null;
  return PriceTier(p, tierProductId(p));
}
