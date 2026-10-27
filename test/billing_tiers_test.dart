import 'package:flutter_test/flutter_test.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';

void main() {
  test('candidate amounts cover the existing tiers and common prices', () {
    for (final a in [9, 49, 75, 99, 199, 499, 799, 999, 1499, 1999, 2499]) {
      expect(kCandidateTierAmounts, contains(a), reason: '₹$a');
    }
    expect(kCandidateTierAmounts.toSet().length, kCandidateTierAmounts.length);
  });

  test('tierForAmount maps a whole price to its product id', () {
    expect(tierForAmount(99)?.productId, 'course_tier_99');
    expect(tierForAmount(499.0)?.productId, 'course_tier_499');
    expect(tierForAmount(0), isNull);
    expect(tierForAmount(99.5), isNull);
  });
}
