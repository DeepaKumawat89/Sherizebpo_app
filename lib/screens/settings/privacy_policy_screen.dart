import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/constants.dart';
 
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Privacy Policy',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Theme.of(context).cardColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(LucideIcons.arrowLeft,
              color: isDark ? Colors.white : AppColors.textDark),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(AppSizes.screenPaddingH),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Last updated: September 16, 2026',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isDark
                            ? Colors.white54
                            : AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildIntro(isDark),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '1. Information We Collect',
                  content: [
                    const _BulletItem(
                      title: 'Personal Identification',
                      body:
                          'Your full name, mobile number, and email address registered during account creation.',
                    ),
                    const _BulletItem(
                      title: 'KYC Documents',
                      body:
                          'Aadhaar card, PAN card, or other government-issued identification documents required for financial compliance and payment eligibility.',
                    ),
                    const _BulletItem(
                      title: 'Bank & Financial Details',
                      body:
                          'Bank account number and IFSC code, which are collected solely to process earnings withdrawals and payouts.',
                    ),
                    const _BulletItem(
                      title: 'Task & Activity Data',
                      body:
                          'Records of tasks accepted, calls made, and submissions completed for quality assurance and earning calculations.',
                    ),
                    const _BulletItem(
                      title: 'Precise Location Data',
                      body:
                          'With your permission, we collect your precise device location only when you perform an attendance action such as check-in, break start, resume, or checkout. Sherize does not continuously track your location.',
                    ),
                    const _BulletItem(
                      title: 'Device & Usage Data',
                      body:
                          'Authentication activity, notification tokens, task activity, and technical error details needed to operate, secure, and improve the app.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '2. How We Use Your Information',
                  content: [
                    const _BulletItem(
                      title: 'Account Management',
                      body:
                          'To create, maintain, and secure your employee account on the Sherize platform.',
                    ),
                    const _BulletItem(
                      title: 'Task Assignment',
                      body:
                          'To match you with appropriate BPO tasks based on your profile and skill eligibility.',
                    ),
                    const _BulletItem(
                      title: 'Attendance Verification',
                      body:
                          'To save the location and address attached to an employee-initiated attendance event and allow authorized Sherize administrators to review that attendance history. We do not use location for advertising.',
                    ),
                    const _BulletItem(
                      title: 'Earnings & Payouts',
                      body:
                          'To accurately calculate your earnings and facilitate bank transfers once admin approval is granted.',
                    ),
                    const _BulletItem(
                      title: 'KYC Compliance',
                      body:
                          'To fulfill legal and regulatory obligations under Indian financial laws (RBI guidelines, PMLA).',
                    ),
                    const _BulletItem(
                      title: 'Customer Support',
                      body:
                          'To resolve issues, answer queries, and improve our services based on your feedback.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '3. Information Sharing',
                  content: [
                    const _BulletItem(
                      title: 'We Do NOT Sell Your Data',
                      body:
                          'Your personal information is never sold or rented to third parties for commercial purposes.',
                    ),
                    const _BulletItem(
                      title: 'Payment Processors',
                      body:
                          'Bank details are shared with verified payment gateways (e.g., Razorpay) solely for processing withdrawals.',
                    ),
                    const _BulletItem(
                      title: 'Legal Requirements',
                      body:
                          'We may disclose information if required by law, court order, or government regulation.',
                    ),
                    const _BulletItem(
                      title: 'Client Businesses',
                      body:
                          'Your task results may be shared with the business client who owns the task, but your personal identity is kept confidential.',
                    ),
                    const _BulletItem(
                      title: 'Address Provider',
                      body:
                          'Precise coordinates are sent to OpenStreetMap Nominatim only when resolving an attendance location into a formatted address. The provider processes this data under its privacy terms.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '4. Data Security',
                  content: [
                    const _BulletItem(
                      title: 'Encrypted Storage',
                      body:
                          'All data is stored on Google Firebase with industry-standard encryption at rest and in transit (TLS/SSL).',
                    ),
                    const _BulletItem(
                      title: 'Access Controls',
                      body:
                          'Strict Firestore Security Rules ensure employees can only access their own data. Admin access is protected by role-based authentication.',
                    ),
                    const _BulletItem(
                      title: 'KYC Document Security',
                      body:
                          'Identity documents are stored in a private Firebase Storage bucket and are not publicly accessible.',
                    ),
                    const _BulletItem(
                      title: 'Incident Response',
                      body:
                          'In the unlikely event of a security breach, affected users will be notified immediately via the registered email address.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '5. Your Rights',
                  content: [
                    const _BulletItem(
                      title: 'Access & Correction',
                      body:
                          'You can view and update your profile information at any time from Settings > Edit Profile.',
                    ),
                    const _BulletItem(
                      title: 'Account Deletion',
                      body:
                          'Request deletion from Settings > Request Account Deletion. We delete your account and associated personal data, except records that must be retained for legal, fraud-prevention, or financial compliance purposes.',
                    ),
                    const _BulletItem(
                      title: 'Data Portability',
                      body:
                          'You may request a copy of your personal data in a standard format by reaching out to support.',
                    ),
                    const _BulletItem(
                      title: 'Opt-out of Notifications',
                      body:
                          'Manage your notification preferences from Settings > Notifications at any time.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '6. App Storage & Operations',
                  content: [
                    const _BulletItem(
                      title: 'Operational Data',
                      body:
                          'We process technical and activity data needed to provide app features, investigate errors, and protect accounts. We do not use this data for third-party advertising.',
                    ),
                    const _BulletItem(
                      title: 'Session Persistence',
                      body:
                          'We store secure authentication tokens locally on your device to keep you logged in across sessions.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '7. Policy Updates',
                  content: [
                    const _BulletItem(
                      title: 'Notification of Changes',
                      body:
                          'We will notify you of any significant changes to this policy via in-app notification or email at least 7 days before they take effect.',
                    ),
                    const _BulletItem(
                      title: 'Continued Use',
                      body:
                          'Continued use of the platform after policy changes constitutes acceptance of the updated terms.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildContactSection(context, isDark),
                const SizedBox(height: AppSizes.xxxl),
              ],
            ),
          ),
        ),
      ),
    );
  }
 
  Widget _buildIntro(bool isDark) {
    return Text(
      'At Sherize, we are committed to protecting your privacy. This Policy explains what information we collect, how we use it, and your rights with respect to it. By using our app, you agree to the practices described in this document.',
      style: TextStyle(
        color: isDark ? Colors.white70 : AppColors.textBody,
        height: 1.65,
        fontSize: 14,
      ),
    );
  }

  Widget _buildSection({
    required bool isDark,
    required String title,
    required List<_BulletItem> content,
  }) {
    final textColor = isDark ? Colors.white70 : AppColors.textBody;
    final headingColor = isDark ? Colors.white : AppColors.textDark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: headingColor,
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
        const SizedBox(height: AppSizes.md),
        for (final item in content)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSizes.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '• ',
                  style: TextStyle(
                    color: textColor,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '${item.title}: ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: item.body),
                      ],
                    ),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildContactSection(BuildContext context, bool isDark) {
    final linkColor = isDark ? AppColors.infoLight : AppColors.info;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Privacy Concerns?',
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.textDark,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        Text(
          'If you have any questions about this Privacy Policy or how your data is handled, please contact our Data Protection Officer.',
          style: TextStyle(
            color: isDark ? Colors.white70 : AppColors.textBody,
            fontSize: 14,
            height: 1.6,
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        TextButton(
          onPressed: () => _openEmail(context, AppConstants.supportEmail),
          style: TextButton.styleFrom(
            foregroundColor: linkColor,
            minimumSize: Size.zero,
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            AppConstants.supportEmail,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        Text(
          'Sherize Team',
          style: TextStyle(
            color: isDark ? Colors.white54 : AppColors.textMuted,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Future<void> _openEmail(BuildContext context, String email) async {
    final uri = Uri(scheme: 'mailto', path: email);
    var launched = false;
    try {
      launched = await launchUrl(uri);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open email. Contact $email.')),
      );
    }
  }
}

class _BulletItem {
  final String title;
  final String body;
  const _BulletItem({required this.title, required this.body});
}
