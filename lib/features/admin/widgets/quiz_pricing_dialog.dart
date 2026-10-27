import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';
import 'package:rrb_course_app/core/di/providers.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';
import 'package:rrb_course_app/features/admin/widgets/play_price_picker.dart';

/// "FREE" or the tier label for a quiz, for admin list chips.
String quizPriceLabel(QuizModel quiz) =>
    quiz.isPaid ? '₹${quiz.price.toStringAsFixed(0)}' : 'FREE';

/// Lets the admin switch an existing mock test between free and paid.
Future<void> showQuizPricingDialog(
    BuildContext context, WidgetRef ref, QuizModel quiz) async {
  var isPaid = quiz.isPaid;
  int? tier = quiz.isPaid ? tierForAmount(quiz.price)?.amount : null;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(quiz.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
        isPaid: isPaid, price: (tier ?? 0).toDouble());
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(isPaid
              ? '"${quiz.title}" is now paid (₹$tier)'
              : '"${quiz.title}" is now free')));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not update price: $e')));
    }
  }
}
