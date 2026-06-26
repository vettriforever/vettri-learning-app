import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rrb_course_app/core/di/providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    if (_hasNavigated) return;

    // Wait for Firebase auth state to be ready
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted || _hasNavigated) return;

    final auth = FirebaseAuth.instance;
    final fbUser = auth.currentUser;

    if (fbUser != null) {
      // Wait for Firestore user data
      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted || _hasNavigated) return;

      final user = ref.read(currentUserProvider);

      if (user.valueOrNull != null) {
        _navigateToHome(user.valueOrNull!.isAdmin);
      } else {
        // Try one more time after delay
        await Future.delayed(const Duration(seconds: 1));

        if (!mounted || _hasNavigated) return;

        final retryUser = ref.read(currentUserProvider).valueOrNull;
        if (retryUser != null) {
          _navigateToHome(retryUser.isAdmin);
        } else {
          _hasNavigated = true;
          context.go('/login');
        }
      }
    } else if (!_hasNavigated) {
      _hasNavigated = true;
      context.go('/login');
    }
  }

  void _navigateToHome(bool isAdmin) {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    if (isAdmin) {
      context.go('/admin');
      return;
    }
    // Keep unverified email/password accounts out until they confirm.
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser != null && !fbUser.emailVerified) {
      context.go('/verify-email');
      return;
    }
    context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'app_icon/logo.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 32),
                Text(
                  'Vettri Academy',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Exam Preparation Made Easy',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 48),
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                Text(
                  'Loading your account...',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
