import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rrb_course_app/core/services/play_price_service.dart';

/// Price selector for paid items. Lists the `course_tier_<amount>` products
/// that exist in Play Console (fetched live) and reports the chosen amount.
class PlayPricePicker extends ConsumerWidget {
  /// Selected amount in ₹, or null.
  final int? value;
  final ValueChanged<int?> onChanged;

  const PlayPricePicker(
      {super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final options = ref.watch(playPriceOptionsProvider);
    void refresh() => ref.invalidate(playPriceOptionsProvider);

    Widget message(String text, {bool error = false}) => Row(
          children: [
            Expanded(
              child: Text(text,
                  style: theme.textTheme.bodySmall?.copyWith(
                      color: error
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant)),
            ),
            TextButton.icon(
              onPressed: refresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Retry'),
            ),
          ],
        );

    return options.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 12),
            Text('Loading prices from Google Play…'),
          ],
        ),
      ),
      error: (e, _) => message('$e', error: true),
      data: (list) {
        if (list.isEmpty) {
          return message('No prices found in Play Console. Create a consumable '
              'in-app product with id course_tier_<amount> (e.g. '
              'course_tier_99 priced ₹99), activate it, then tap Retry.');
        }
        final selected = list.where((o) => o.amount == value).firstOrNull;
        final missing = value != null && selected == null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    // Keyed so the field picks up a value restored after the
                    // list loads.
                    key: ValueKey('price-$value-${list.length}'),
                    initialValue: value,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Price (from Google Play)',
                      prefixIcon: Icon(Icons.currency_rupee_rounded),
                    ),
                    hint: const Text('Select a price'),
                    items: [
                      if (missing)
                        DropdownMenuItem(
                          value: value,
                          child: Text('₹$value — not found in Play Console',
                              style: TextStyle(color: theme.colorScheme.error)),
                        ),
                      for (final o in list)
                        DropdownMenuItem(
                          value: o.amount,
                          child: Text(o.priceMismatch
                              ? '${o.playPrice}  ⚠ id says ₹${o.amount}'
                              : o.playPrice),
                        ),
                    ],
                    onChanged: onChanged,
                  ),
                ),
                IconButton(
                  tooltip: 'Reload from Google Play',
                  onPressed: refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              missing
                  ? 'This price has no product in Play Console, so users '
                      'cannot buy it. Pick another price.'
                  : selected?.priceMismatch ?? false
                      ? 'Play Console charges ${selected!.playPrice} for '
                          '${selected.productId}. Fix the price in the Console '
                          'or pick another.'
                      : 'To add a price, create product course_tier_<amount> '
                          'in Play Console and tap reload.',
              style: theme.textTheme.bodySmall?.copyWith(
                  color: missing || (selected?.priceMismatch ?? false)
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant),
            ),
          ],
        );
      },
    );
  }
}
