import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Privacy Policy for the Vettri Academy app.
///
/// PRODUCTION TODO: Have this policy reviewed by legal counsel and update the
/// company name, contact email and effective date below before publishing.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const String _effectiveDate = '21 June 2026';
  static const String _contactEmail = 'vettriforever@gmail.com';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/profile'),
        ),
        title: const Text('Privacy Policy'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            'Last updated: $_effectiveDate',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontStyle: FontStyle.italic,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'This Privacy Policy explains how Vettri Academy ("we", "us") collects, '
            'uses and protects your information when you use the Vettri Academy App '
            '("App"), distributed through the Google Play Store. By using the App '
            'you agree to the practices described in this policy.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),

          ..._sections.map((s) => _PolicySection(title: s.title, body: s.body)),

          const SizedBox(height: 8),
          Divider(color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 12),
          Text(
            'Questions about this Privacy Policy? Contact us at $_contactEmail.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Section {
  final String title;
  final String body;
  const _Section(this.title, this.body);
}

const List<_Section> _sections = [
  _Section(
    '1. Information We Collect',
    'We collect only the data needed to run the App: your name, email address '
        'and profile photo when you create an account or sign in with Google; '
        'your purchased courses, quiz attempts and results; payment confirmation '
        'details used to verify a purchase; and basic device information '
        'required to deliver push notifications.',
  ),
  _Section(
    '2. How We Use Your Information',
    'We use your information to create and manage your account, grant access to '
        'purchased courses, save your quiz history and progress, process and '
        'verify payments, send you course and payment updates via notifications, '
        'and respond to your support requests. We do not use your data for any '
        'purpose other than operating and improving the App.',
  ),
  _Section(
    '3. Legal Basis & Consent',
    'We process your personal data on the basis of your consent (given when you '
        'create an account and grant permissions) and to perform the services '
        'you request. You can withdraw consent at any time by deleting your '
        'account or revoking permissions in your device settings.',
  ),
  _Section(
    '4. Device Permissions',
    'The App may request the following permissions, each only when needed: '
        'Camera and Photos/Storage (to set a profile picture) and Notifications '
        '(to send course and payment updates via Firebase Cloud Messaging). You '
        'can revoke any permission at any time in your device settings.',
  ),
  _Section(
    '5. Third-Party Services',
    'The App relies on trusted third-party services that process limited data '
        'on our behalf: Google Firebase (authentication, database, storage, '
        'messaging), Google Sign-In, Amazon Web Services S3 (media hosting), and '
        'Google Play Billing (payments). These providers process data under '
        'their own privacy policies. Payments are handled entirely by Google '
        'Play; we never receive or store your card, bank or UPI details. We only '
        'record which course you bought, the amount and the Google Play order '
        'identifier.',
  ),
  _Section(
    '6. Data Sharing',
    'We do not sell or rent your personal data. We share data only with the '
        'service providers listed above to operate the App, or where required by '
        'law, regulation or a valid legal request.',
  ),
  _Section(
    '7. Data Retention',
    'We retain your personal data for as long as your account is active. When '
        'you delete your account, we remove your personal profile data and quiz '
        'history from our active systems within 30 days, except where we must '
        'retain limited records (such as payment transaction records) to meet '
        'legal and accounting obligations.',
  ),
  _Section(
    '8. Data Security',
    'We use industry-standard safeguards, including encrypted connections and '
        'access controls provided by Google Firebase, to protect your data '
        'against unauthorised access, alteration or disclosure. No method of '
        'transmission or storage is completely secure, but we work to protect '
        'your information at all times.',
  ),
  _Section(
    '9. Your Rights & Account Deletion',
    'You may access and update your profile information within the App at any '
        'time. You may delete your account from the Profile screen, or by '
        'emailing us at the address below. Deleting your account removes your '
        'personal data as described in the Data Retention section above.',
  ),
  _Section(
    '10. Children’s Privacy',
    'The App is intended for users preparing for competitive examinations and '
        'is not directed at children under 13. We do not knowingly collect '
        'personal data from children under 13. If you believe a child has '
        'provided us data, contact us and we will delete it.',
  ),
  _Section(
    '11. Changes to This Policy',
    'We may update this Privacy Policy from time to time. Material changes will '
        'be notified within the App and reflected in the "Last updated" date '
        'above. Continued use of the App after changes take effect constitutes '
        'acceptance of the revised policy.',
  ),
];

class _PolicySection extends StatelessWidget {
  final String title;
  final String body;
  const _PolicySection({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}
