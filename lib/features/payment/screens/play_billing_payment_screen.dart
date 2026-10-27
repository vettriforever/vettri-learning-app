import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:rrb_course_app/core/constants/billing_tiers.dart';
import 'package:rrb_course_app/core/di/providers.dart';

/// Buys a course or a paid mock test through **Google Play Billing** (Play
/// Store compliant path).
///
/// Each course price maps to a fixed [PriceTier], which maps to a Play product
/// id (e.g. `course_tier_199`). Those products MUST be created in the Play
/// Console as **consumable** in-app products with the matching price — multiple
/// courses share a tier, so the product is consumed after each purchase and the
/// actual course entitlement is stored in Firestore.
///
/// NOTE: purchases are granted client-side. For production you should verify the
/// purchase token server-side (Play Developer API via a Cloud Function) before
/// granting — see Phase 3 of the billing plan.
class PlayBillingPaymentScreen extends ConsumerStatefulWidget {
  const PlayBillingPaymentScreen(
      {super.key, required this.itemId, this.isQuiz = false});

  /// Course id, or quiz id when [isQuiz]. Either way the entitlement is stored
  /// in the user's `purchasedCourses` list.
  final String itemId;
  final bool isQuiz;

  @override
  ConsumerState<PlayBillingPaymentScreen> createState() =>
      _PlayBillingPaymentScreenState();
}

class _PlayBillingPaymentScreenState
    extends ConsumerState<PlayBillingPaymentScreen> {
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;

  ProductDetails? _product;
  PriceTier? _tier;
  String? _courseTitle;
  double _amount = 0;

  bool _loading = true;
  bool _processing = false;
  String? _error; // fatal load error (no product / store unavailable)

  @override
  void initState() {
    super.initState();
    _sub = _iap.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (e) => _snack('Purchase error: $e', Colors.red),
    );
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final String title;
      final double price;
      if (widget.isQuiz) {
        final quiz =
            await ref.read(quizServiceProvider).getQuiz(widget.itemId);
        if (quiz == null) {
          _fail('Mock test not found.');
          return;
        }
        if (!quiz.isPaid) {
          _fail('This mock test is free — no purchase needed.');
          return;
        }
        title = quiz.title;
        price = quiz.price;
      } else {
        final course =
            await ref.read(firestoreServiceProvider).getCourse(widget.itemId);
        if (course == null) {
          _fail('Course not found.');
          return;
        }
        title = course.title;
        price = course.price;
      }
      _courseTitle = title;
      _amount = price;
      _tier = tierForAmount(price);
      if (_tier == null) {
        _fail('This ${widget.isQuiz ? 'mock test' : 'course'}\'s price '
            '(₹${price.toStringAsFixed(0)}) is not a valid price tier. Edit it '
            'in admin and pick a tier.');
        return;
      }

      if (!await _iap.isAvailable()) {
        _fail('Google Play Billing is not available on this device.');
        return;
      }

      final resp = await _iap.queryProductDetails({_tier!.productId});
      if (resp.productDetails.isEmpty) {
        _fail('Product "${_tier!.productId}" is not set up in Play Console '
            'yet (create it as a consumable in-app product priced '
            '${_tier!.label}).');
        return;
      }
      _product = resp.productDetails.first;
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      _fail('Could not start Play Billing: $e');
    }
  }

  Future<void> _startPayment() async {
    final product = _product;
    if (product == null) return;
    setState(() => _processing = true);
    try {
      final param = PurchaseParam(productDetails: product);
      // Consumable: the same tier product can be bought again for other courses.
      await _iap.buyConsumable(purchaseParam: param);
    } catch (e) {
      _snack('Could not open Play Billing: $e', Colors.red);
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _onPurchaseUpdates(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      switch (p.status) {
        case PurchaseStatus.pending:
          if (mounted) setState(() => _processing = true);
          break;
        case PurchaseStatus.error:
          _snack('Payment failed: ${p.error?.message ?? 'unknown error'}',
              Colors.red);
          if (mounted) setState(() => _processing = false);
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          break;
        case PurchaseStatus.canceled:
          _snack('Payment cancelled.', Colors.orange);
          if (mounted) setState(() => _processing = false);
          if (p.pendingCompletePurchase) await _iap.completePurchase(p);
          break;
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _grantAndComplete(p);
          break;
      }
    }
  }

  Future<void> _grantAndComplete(PurchaseDetails p) async {
    try {
      final firestore = ref.read(firestoreServiceProvider);
      final user = ref.read(authRepositoryProvider).currentUser;
      if (user != null) {
        await firestore.addCourseToPurchased(user.id, widget.itemId);
        await firestore.recordPurchase(
          userId: user.id,
          courseId: widget.itemId,
          amount: _amount,
          userEmail: user.email,
          courseTitle: _courseTitle,
          paymentId: p.purchaseID,
        );
      }
      // Acknowledge/consume so Google finalises the order.
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);

      if (mounted) {
        if (widget.isQuiz) {
          // Back to the test list, where this test is now unlocked.
          _snack('Payment successful! Mock test unlocked.', Colors.green);
          context.canPop() ? context.pop() : context.go('/');
        } else {
          _snack('Payment successful! Course activated.', Colors.green);
          context.go('/');
        }
      }
    } catch (e) {
      if (p.pendingCompletePurchase) await _iap.completePurchase(p);
      if (mounted) {
        _snack('Payment done but activation failed: $e', Colors.orange);
        context.go('/');
      }
    }
  }

  void _fail(String message) {
    if (mounted) {
      setState(() {
        _loading = false;
        _error = message;
      });
    }
  }

  void _snack(String m, Color c) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), backgroundColor: c));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Payment')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.error_outline,
                        size: 56, color: theme.colorScheme.error),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                  ],
                ),
              )
            : Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: theme.colorScheme.shadow.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: [
                        Icon(
                            widget.isQuiz
                                ? Icons.quiz_rounded
                                : Icons.school_rounded,
                            size: 48,
                            color: theme.colorScheme.primary),
                        const SizedBox(height: 12),
                        Text(
                            _courseTitle ??
                                (widget.isQuiz ? 'Mock test' : 'Course'),
                            style: theme.textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 8),
                        Text(_product?.price ?? '₹${_amount.toStringAsFixed(0)}',
                            style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.green)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _processing ? null : _startPayment,
                      icon: _processing
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.shop),
                      label: Text(_processing
                          ? 'Processing…'
                          : 'Buy with Google Play'),
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Secure purchase via Google Play.',
                    style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
      ),
    );
  }
}
