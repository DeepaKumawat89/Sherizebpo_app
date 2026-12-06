import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
 
class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Terms of Service'),
        toolbarHeight: 76,
        centerTitle: false,
        backgroundColor: isDark ? AppColors.secondary : AppColors.primaryDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: isDark
                ? AppDecorations.darkGradient
                : AppDecorations.primaryGradient,
          ),
        ),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            bottom: Radius.circular(AppSizes.radiusXxl),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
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
                  'Effective from: April 1, 2025',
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
                  title: '1. Eligibility & Account Registration',
                  content: [
                    const _BulletItem(
                      title: 'Age Requirement',
                      body:
                          'You must be at least 18 years of age to register and use the Sherize platform.',
                    ),
                    const _BulletItem(
                      title: 'Accurate Information',
                      body:
                          'You agree to provide accurate, complete, and current information during registration. Providing false information may result in immediate account termination.',
                    ),
                    const _BulletItem(
                      title: 'One Account Per Person',
                      body:
                          'Each individual is permitted only one employee account. Creating multiple accounts for any reason is strictly prohibited and will result in a permanent ban.',
                    ),
                    const _BulletItem(
                      title: 'Account Security',
                      body:
                          'You are responsible for maintaining the confidentiality of your login credentials. Any activity under your account is your responsibility.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '2. Task Completion & Work Standards',
                  content: [
                    const _BulletItem(
                      title: 'Honest Performance',
                      body:
                          'You must complete all accepted tasks honestly and in good faith. Fabricating calls, falsifying task results, or misrepresenting your work is a serious violation.',
                    ),
                    const _BulletItem(
                      title: 'Task Acceptance',
                      body:
                          'Accepting a task constitutes a commitment to attempt it. Repeatedly accepting tasks without completion may result in account restrictions.',
                    ),
                    const _BulletItem(
                      title: 'Script Adherence',
                      body:
                          'For calling tasks, you are required to follow the provided client scripts and guidelines. Deviating in a way that harms the client relationship is prohibited.',
                    ),
                    const _BulletItem(
                      title: 'Lead Data Confidentiality',
                      body:
                          'All lead information (customer phone numbers, names, etc.) provided for tasks is strictly confidential and must not be shared, stored, or used outside the platform.',
                    ),
                    const _BulletItem(
                      title: 'Quality Standards',
                      body:
                          'Submissions are reviewed by our admin team. Low-quality or fraudulent submissions may be rejected without payment and could lead to deductions or suspension.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '3. Earnings, Payments & Withdrawals',
                  content: [
                    const _BulletItem(
                      title: 'Pending Approval',
                      body:
                          'All earnings are placed in a "Pending" state following task submission. Funds are only released and added to your wallet after admin review and approval.',
                    ),
                    const _BulletItem(
                      title: 'Minimum Withdrawal Limit',
                      body:
                          'A minimum wallet balance is required before you can initiate a withdrawal. This minimum amount is subject to change and will be communicated within the app.',
                    ),
                    const _BulletItem(
                      title: 'Bank Details Accuracy',
                      body:
                          'You are responsible for ensuring your bank account number and IFSC code are accurate. We are not liable for failed transfers due to incorrect bank details provided by you.',
                    ),
                    const _BulletItem(
                      title: 'Tax Deductions (TDS)',
                      body:
                          'As per applicable Indian tax laws, TDS (Tax Deducted at Source) may be deducted from payouts where applicable. You are responsible for your own tax obligations.',
                    ),
                    const _BulletItem(
                      title: 'KYC Requirement for Payouts',
                      body:
                          'Your KYC (Know Your Customer) must be verified and approved before any withdrawal request can be processed. This is a mandatory legal requirement.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '4. Prohibited Conduct',
                  content: [
                    const _BulletItem(
                      title: 'Fraud & Misrepresentation',
                      body:
                          'Submitting fake call logs, generating artificial task completions, or any other form of fraud results in immediate permanent termination and may be reported to law enforcement.',
                    ),
                    const _BulletItem(
                      title: 'Data Misuse',
                      body:
                          'Sharing, selling, or misusing any customer lead data or platform information accessed through the app is strictly prohibited.',
                    ),
                    const _BulletItem(
                      title: 'Platform Manipulation',
                      body:
                          'Using automated bots, scripts, or any tools to manipulate task acceptance, call simulation, or any other platform feature is forbidden.',
                    ),
                    const _BulletItem(
                      title: 'Harassment',
                      body:
                          'Any form of harassment—toward customers, platform administrators, or fellow team members—will result in immediate suspension.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '5. Termination & Suspension',
                  content: [
                    const _BulletItem(
                      title: 'By You',
                      body:
                          'You may terminate your account at any time by contacting our support team. Pending earnings at the time of termination will be processed after a 30-day review period.',
                    ),
                    const _BulletItem(
                      title: 'By Us',
                      body:
                          'We reserve the right to suspend or permanently terminate your account for any violation of these Terms, without prior notice if the violation is severe.',
                    ),
                    const _BulletItem(
                      title: 'Effect of Termination',
                      body:
                          'Upon termination, your access to the platform, tasks, and wallet will be revoked. Accumulated earnings from verified tasks before termination will be processed as per our policy.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '6. Changes to These Terms',
                  content: [
                    const _BulletItem(
                      title: 'Right to Modify',
                      body:
                          'We reserve the right to modify these Terms at any time. We will provide at least 7 days notice for material changes via in-app notification or registered email.',
                    ),
                    const _BulletItem(
                      title: 'Acceptance of Changes',
                      body:
                          'Continued use of the platform after the effective date of the revised Terms constitutes your acceptance of the new terms.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSizes.xl),
 
                _buildSection(
                  isDark: isDark,
                  title: '7. Governing Law',
                  content: [
                    const _BulletItem(
                      title: 'Jurisdiction',
                      body:
                          'These Terms are governed by the laws of India. Any disputes arising out of or in connection with these Terms shall be subject to the exclusive jurisdiction of the courts in Hyderabad, Telangana, India.',
                    ),
                    const _BulletItem(
                      title: 'Dispute Resolution',
                      body:
                          'We encourage dispute resolution through direct negotiation first. If unresolved within 30 days, disputes shall be settled through binding arbitration as per the Arbitration and Conciliation Act, 1996.',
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
    return Container(
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  AppColors.primary.withValues(alpha: 0.22),
                  AppColors.primaryDark.withValues(alpha: 0.08),
                ]
              : [
                  AppColors.primary.withValues(alpha: 0.12),
                  AppColors.infoBg,
                ],
        ),
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              boxShadow: AppDecorations.primaryShadow(alpha: 0.2),
            ),
            child: const Icon(
              LucideIcons.fileText,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Text(
              'Please read these Terms of Service ("Terms") carefully before using the Sherize platform. By accessing or using the app, you agree to be bound by these Terms. If you do not agree, you must not use the platform.',
              style: TextStyle(
                color: isDark ? Colors.white70 : AppColors.textBody,
                height: 1.55,
                fontSize: 14,
              ),
            ),
          ),
        ],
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

    return Container(
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.035)
            : Colors.white,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.border.withValues(alpha: 0.65),
        ),
        boxShadow: isDark ? null : AppDecorations.shadowSm,
      ),
      child: Column(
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
      ),
    );
  }

  Widget _buildContactSection(BuildContext context, bool isDark) {
    final linkColor = isDark ? AppColors.primaryLight : AppColors.primary;
    const email = 'legal@sherize.app';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.1 : 0.05),
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.24 : 0.14),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        Text(
          'Questions About These Terms?',
          style: TextStyle(
            color: isDark ? Colors.white : AppColors.textDark,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        Text(
          'For any legal queries or disputes, please contact our support team.',
          style: TextStyle(
            color: isDark ? Colors.white70 : AppColors.textBody,
            fontSize: 14,
            height: 1.6,
          ),
        ),
        const SizedBox(height: AppSizes.sm),
        TextButton(
          onPressed: () => _openEmail(context, email),
          style: TextButton.styleFrom(
            foregroundColor: linkColor,
            minimumSize: Size.zero,
            padding: EdgeInsets.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            email,
            style: TextStyle(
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
      ),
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
