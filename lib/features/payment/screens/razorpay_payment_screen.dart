import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:rrb_course_app/core/constants/app_constants.dart';
import 'package:rrb_course_app/core/di/providers.dart';

class RazorpayPaymentScreen extends ConsumerStatefulWidget {
  const RazorpayPaymentScreen({super.key, required this.courseId});
  final String courseId;

  @override
  ConsumerState<RazorpayPaymentScreen> createState() => _RazorpayPaymentScreenState();
}

class _RazorpayPaymentScreenState extends ConsumerState<RazorpayPaymentScreen> {
  late Razorpay _razorpay;
  double _amount = 0;
  String? _courseTitle;
  bool _loading = true;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _loadCourse();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _loadCourse() async {
    final course = await ref.read(firestoreServiceProvider).getCourse(widget.courseId);
    if (mounted) {
      setState(() {
        _amount = course?.price ?? 0;
        _courseTitle = course?.title;
        _loading = false;
      });
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    // Payment successful - auto-activate course
    try {
      final firestoreService = ref.read(firestoreServiceProvider);
      final auth = ref.read(authRepositoryProvider);
      final user = auth.currentUser;

      if (user != null) {
        await firestoreService.addCourseToPurchased(user.id, widget.courseId);
        await firestoreService.recordPurchase(
          userId: user.id,
          courseId: widget.courseId,
          amount: _amount,
          userEmail: user.email,
          courseTitle: _courseTitle,
          paymentId: response.paymentId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment successful! Course activated.'),
            backgroundColor: Colors.green,
          ),
        );
        // Navigate to home
        context.go('/');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Payment done but activation failed: $e'),
            backgroundColor: Colors.orange,
          ),
        );
        context.go('/');
      }
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment failed: ${response.message}'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _processing = false;
      });
    }
  }

  Future<void> _startPayment() async {
    setState(() {
      _processing = true;
    });

    // Amount in paise (multiply by 100)
    final amountInPaise = (_amount * 100).toInt();

    final options = {
      'key': kRazorpayKeyId,
      'amount': amountInPaise,
      'currency': 'INR',
      'name': 'Vettri Academy',
      'description': _courseTitle ?? 'Course Purchase',
      'prefill': {
        'contact': '',
        'email': '',
      },
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error starting payment: $e'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _processing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final theme = Theme.of(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [theme.colorScheme.primaryContainer.withValues(alpha: 0.3), theme.colorScheme.surface],
        )),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 60,
                floating: false,
                pinned: true,
                leading: IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.arrow_back, color: theme.colorScheme.onSurface),
                  ),
                  onPressed: () => context.pop(),
                ),
                title: Text('Payment', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                centerTitle: true,
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      // Course Info Card
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: theme.colorScheme.shadow.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.school_rounded, size: 48, color: theme.colorScheme.primary),
                            const SizedBox(height: 12),
                            Text(_courseTitle ?? 'Course', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text('₹${_amount.toStringAsFixed(0)}', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold, color: Colors.green)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Razorpay Payment Card
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: theme.colorScheme.shadow.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          children: [
                            const Icon(Icons.payment_rounded, size: 64, color: Color(0xFF3399FE)),
                            const SizedBox(height: 16),
                            Text('Pay securely with Razorpay', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                            const SizedBox(height: 8),
                            Text('Secure payment via Razorpay\nUPI, Cards, Wallets & Net Banking', style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _processing ? null : _startPayment,
                                icon: _processing
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.lock),
                                label: Text(_processing ? 'Processing...' : 'Pay ₹${_amount.toStringAsFixed(0)}'),
                                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Instructions
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            Row(children: [
                              Icon(Icons.info_outline, color: theme.colorScheme.primary),
                              const SizedBox(width: 12),
                              Text('Payment Info', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                            ]),
                            const SizedBox(height: 12),
                            Text('1. Click Pay to proceed with Razorpay\n2. Complete payment on Razorpay gateway\n3. Payment confirmation will be shown', style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
