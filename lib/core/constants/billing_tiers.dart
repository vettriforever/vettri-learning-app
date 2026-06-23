/// Fixed price tiers for paid courses / quizzes.
///
/// Google Play Billing can only charge **pre-created products with a fixed
/// price** (set in the Play Console), not an arbitrary amount from Firestore.
/// We therefore constrain every paid item to one of these tiers. Each tier maps
/// to a Google Play product id that MUST be created in the Play Console with the
/// SAME price (an in-app product, e.g. `course_tier_199` priced at ₹199).
///
/// Razorpay (user-choice billing) charges the same [amount] directly, so the two
/// payment paths stay in sync.
class PriceTier {
  final int amount; // whole rupees (₹)
  final String productId; // Google Play product id (create in Play Console)
  const PriceTier(this.amount, this.productId);

  String get label => '₹$amount';
}

/// The allowed prices. Keep this list identical to the products you create in
/// Play Console. To add a new price, add a tier here AND create the matching
/// product in the Console.
const List<PriceTier> kPriceTiers = [
  PriceTier(499, 'course_tier_499'),
  PriceTier(799, 'course_tier_799'),
  PriceTier(999, 'course_tier_999'),
  PriceTier(1499, 'course_tier_1499'),
  PriceTier(1999, 'course_tier_1999'),
  PriceTier(2499, 'course_tier_2499'),
];

/// The tier matching a stored price, or null if it doesn't line up with a tier
/// (e.g. an old course saved before tiers existed).
PriceTier? tierForAmount(num price) {
  final p = price.round();
  for (final t in kPriceTiers) {
    if (t.amount == p) return t;
  }
  return null;
}
