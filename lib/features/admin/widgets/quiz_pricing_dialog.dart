import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/features/admin/widgets/play_price_picker.dart';

/// "FREE" or the tier label for a quiz, for admin list chips.
String quizPriceLabel(QuizModel quiz) =>
    quiz.isPaid ? '₹${quiz.price.toStringAsFixed(0)}' : 'FREE';

/// Lets the admin edit an existing mock test: its language and whether it is
/// free or paid.
Future<void> showQuizPricingDialog(
    BuildContext context, WidgetRef ref, QuizModel quiz) async {
  var isPaid = quiz.isPaid;
  int? tier = quiz.isPaid ? tierForAmount(quiz.price)?.amount : null;
  var language = quiz.language;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(quiz.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Test language',
                style: Theme.of(ctx).textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: kQuizLanguages.entries
                  .map((e) => ButtonSegment(value: e.key, label: Text(e.value)))
                  .toList(),
              selected: {language},
              onSelectionChanged: (s) => setState(() => language = s.first),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(isPaid ? 'Paid mock test' : 'Free mock test'),
              value: isPaid,
              onChanged: (v) => setState(() => isPaid = v),
            ),
            if (isPaid)
              PlayPricePicker(
                value: tier,
                onChanged: (v) => setState(() => tier = v),
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: isPaid && tier == null
                ? null
                : () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
  if (saved != true) return;

  try {
    await ref.read(quizServiceProvider).updateQuizPricing(quiz.id,
        isPaid: isPaid, price: (tier ?? 0).toDouble(), language: language);
    if (context.mounted) {
      final lang = kQuizLanguages[language];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isPaid
              ? '"${quiz.title}" saved: $lang, paid (₹$tier)'
              : '"${quiz.title}" saved: $lang, free')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save changes: $e')));
    }
  }
}
