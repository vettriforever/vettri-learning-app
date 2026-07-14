import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rrb_course_app/core/di/providers.dart';

/// Shown after first-time signup (or when an unverified user signs in).
/// Auto-detects when the email has been verified and moves the user on.
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen>
    with WidgetsBindingObserver {
  Timer? _pollTimer;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Quietly poll Firebase so the screen advances on its own once the user
    // taps the link in their inbox.
    _pollTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => _checkVerified(silent: true),
    );
    // A verification email was already sent by signup/login — start the
    // resend cooldown so we don't spam the user.
    _startCooldown();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user typically taps the verification link in their email/browser and
    // then switches back here. Check immediately on resume so we redirect into
    // the app right away instead of waiting for the next poll tick.
    if (state == AppLifecycleState.resumed) {
      _checkVerified(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown--);
      }
    });
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      _startCooldown();
      _snack('Verification email sent.');
    } catch (_) {
      _snack('Could not send email right now. Please try again later.');
    }
  }

  Future<void> _checkVerified({bool silent = false}) async {
    if (_checking) return;
    _checking = true;
    try {
      final verified =
          await ref.read(authRepositoryProvider).reloadAndCheckEmailVerified();
      if (verified && mounted) {
        _pollTimer?.cancel();
        _goNext();
      } else if (!silent && mounted) {
        _snack('Not verified yet. Open the link in your email, then tap again.');
      }
    } catch (_) {
      if (!silent && mounted) _snack('Could not check status. Please try again.');
    } finally {
      _checking = false;
    }
  }

  void _goNext() {
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user?.isAdmin == true) {
      context.go('/admin');
    } else {
      context.go('/');
    }
  }

  Future<void> _useAnotherAccount() async {
    await ref.read(authRepositoryProvider).signOut();
    if (mounted) context.go('/login');
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = FirebaseAuth.instance.currentUser?.email ?? 'your email';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Center(
                child: Container(
                  padding: const EdgeInsets.all(26),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.10),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.mark_email_unread_outlined,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                'Verify your email',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  style: theme.textTheme.bodyMedium,
                  children: [
                    const TextSpan(text: 'We sent a verification link to\n'),
                    TextSpan(
                      text: email,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const TextSpan(
                      text:
                          '.\n\nOpen it, then return here — this screen updates automatically once you\'re verified.',
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 36),
              FilledButton(
                onPressed: _checking ? null : () => _checkVerified(),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _checking
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text("I've verified — Continue"),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _cooldown > 0 ? null : _resend,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  _cooldown > 0 ? 'Resend email in ${_cooldown}s' : 'Resend email',
                ),
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: _useAnotherAccount,
                child: const Text('Use a different account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
