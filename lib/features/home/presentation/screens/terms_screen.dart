import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Terms & Conditions for the Vettri Academy app.
///
/// PRODUCTION TODO: Have these terms reviewed by legal counsel and update the
/// company name, contact email and effective date below before publishing.
class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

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
        title: const Text('Terms & Conditions'),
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
            'Please read these Terms & Conditions ("Terms") carefully before '
            'using the Vettri Academy App ("App"), distributed through the Google '
            'Play Store. By downloading, creating an account, or using the App '
            'you agree to be bound by these Terms and by the Google Play Terms '
            'of Service.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),

          ..._sections.map((s) => _TermsSection(title: s.title, body: s.body)),

          const SizedBox(height: 8),
          Divider(color: theme.colorScheme.outlineVariant),
          const SizedBox(height: 12),
          Text(
            'Questions about these Terms? Contact us at $_contactEmail.',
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
    '1. Acceptance of Terms',
    'By accessing or using the App you confirm that you are at least 18 years '
        'of age (or using the App under the supervision of a parent or guardian) '
        'and that you accept these Terms and our Privacy Policy. The App is '
        'distributed via the Google Play Store and your use is also subject to '
        'Google Play’s terms. If you do not agree, please do not use the App.',
  ),
  _Section(
    '2. Accounts',
    'Creating an account requires a valid email address or Google Sign-In. You '
        'are responsible for maintaining the confidentiality of your account '
        'credentials and for all activity under your account. You agree to '
        'provide accurate information and keep it up to date. We may suspend or '
        'terminate accounts that violate these Terms.',
  ),
  _Section(
    '3. Data We Collect',
    'In line with the Google Play User Data policy, we collect only the data '
        'needed to run the App: your name, email address and profile photo '
        '(account); your purchased courses and quiz results (app functionality); '
        'and payment confirmation details (to grant course access). We do not '
        'sell your personal data. Full details are in our Privacy Policy.',
  ),
  _Section(
    '4. Device Permissions',
    'The App may request the following permissions, each only when needed and '
        'with your consent: Camera and Photos/Storage (to set a profile picture), '
        'and Notifications (to send course and payment updates via Firebase Cloud '
        'Messaging). You can revoke any permission at any time in your device '
        'settings.',
  ),
  _Section(
    '5. Third-Party Services',
    'The App relies on third-party services that process limited data on our '
        'behalf, including Google Firebase (authentication, database, storage, '
        'messaging), Google Sign-In, Amazon Web Services S3 (media hosting), and '
        'Google Play Billing (payments). Their use of data is governed by '
        'their own privacy policies.',
  ),
  _Section(
    '6. Courses & Content',
    'All study materials, mock tests, PDFs, videos and other content are '
        'provided for your personal, non-commercial exam preparation only. '
        'Content is owned by Vettri Academy or its licensors and is protected by '
        'copyright. You may not copy, redistribute, resell, screen-record or '
        'publicly share any content without our written permission.',
  ),
  _Section(
    '7. Payments & Refunds',
    'Paid courses are sold at the prices shown in the App, inclusive of '
        'applicable taxes. Payments are processed by Google Play Billing; we '
        'never receive or store your card, bank or UPI details. Your purchase '
        'is also subject to the Google Play Terms of Service. As courses grant '
        'immediate access to digital content, payments are generally '
        'non-refundable once access is provided. Refunds are handled by Google '
        'Play — request one through your Google Play order history. If you were '
        'charged in error or did not receive access, contact us within 7 days '
        'and we will help.',
  ),
  _Section(
    '8. Account & Data Deletion',
    'You may delete your account at any time from Profile, or by emailing us at '
        'the address below. As required by Google Play, deleting your account '
        'removes your personal profile data and quiz history from our active '
        'systems within 30 days, except where we must retain limited records '
        '(such as payment transaction records) to meet legal obligations.',
  ),
  _Section(
    '9. Acceptable Use',
    'You agree not to misuse the App, including by attempting to gain '
        'unauthorised access, reverse-engineering the App, sharing paid content, '
        'uploading unlawful or infringing material, or interfering with other '
        'users. We may remove content and restrict access for violations.',
  ),
  _Section(
    '10. Children’s Privacy',
    'The App is intended for users preparing for competitive examinations and '
        'is not directed at children under 13. We do not knowingly collect '
        'personal data from children under 13. If you believe a child has '
        'provided us data, contact us and we will delete it.',
  ),
  _Section(
    '11. Disclaimer & Limitation of Liability',
    'The App and its content are provided "as is" for educational purposes. '
        'While we strive for accuracy, we do not guarantee the materials are '
        'error-free or that using the App will produce any particular exam '
        'outcome. To the maximum extent permitted by law, Vettri Academy shall not '
        'be liable for any indirect, incidental or consequential damages arising '
        'from your use of, or inability to use, the App.',
  ),
  _Section(
    '12. Changes to These Terms',
    'We may update these Terms from time to time. Material changes will be '
        'notified within the App and reflected in the "Last updated" date above. '
        'Continued use of the App after changes take effect constitutes '
        'acceptance of the revised Terms.',
  ),
  _Section(
    '13. Governing Law',
    'These Terms are governed by the laws of India. Any disputes shall be '
        'subject to the exclusive jurisdiction of the courts of India.',
  ),
];

class _TermsSection extends StatelessWidget {
  final String title;
  final String body;
  const _TermsSection({required this.title, required this.body});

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
