import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../services/security_service.dart';
import '../../services/meta_attribution_service.dart';
import 'passcode_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _openPlayStore() async {
    final uri = Uri.parse(AppConstants.playStoreUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      SnackBarUtils.showError('Could not open the app store');
    }
  }

  Future<void> _requestAccountDeletion() async {
    final uri = Uri(
      scheme: 'mailto',
      path: AppConstants.supportEmail,
      query:
          'subject=${Uri.encodeComponent('Sherize account deletion request')}'
          '&body=${Uri.encodeComponent('Please delete my Sherize account and associated personal data.\n\nRegistered email or Employee ID: ')}',
    );
    bool launched;
    try {
      launched = await launchUrl(uri);
    } on PlatformException {
      launched = false;
    }
    if (!launched) {
      SnackBarUtils.showError(
          'Could not open email. Contact ${AppConstants.supportEmail}.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Settings'),
        toolbarHeight: 76,
        backgroundColor: isDark ? AppColors.secondary : AppColors.primaryDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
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
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.screenPaddingH,
          vertical: AppSizes.screenPaddingV,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSettingsIntro(context),
                const SizedBox(height: AppSizes.xxl),
                _sectionLabel(
                  context,
                  'Security',
                  LucideIcons.shieldCheck,
                ),
                const SizedBox(height: AppSizes.md),
                Consumer<SecurityService>(
                  builder: (context, security, _) {
                    return _card(context, [
                      SwitchListTile(
                        activeThumbColor: AppColors.primary,
                        activeTrackColor:
                            AppColors.primary.withValues(alpha: 0.38),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSizes.lg, vertical: AppSizes.xs),
                        secondary: _iconTile(
                          isDark: isDark,
                          background: AppColors.primary.withValues(
                            alpha: isDark ? 0.22 : 0.1,
                          ),
                          child: Icon(LucideIcons.lock,
                              color: isDark
                                  ? AppColors.primaryLight
                                  : AppColors.primary,
                              size: 20),
                        ),
                        title: Text('App Lock',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                              color: isDark ? Colors.white : AppColors.textDark,
                            )),
                        subtitle: Text(
                          security.isPasscodeEnabled
                              ? 'Passcode enabled'
                              : 'Passcode disabled',
                          style: TextStyle(
                            fontSize: 13,
                            color:
                                isDark ? Colors.white38 : AppColors.textMuted,
                          ),
                        ),
                        value: security.isPasscodeEnabled,
                        onChanged: (value) {
                          if (value) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const PasscodeScreen(
                                      mode: PasscodeMode.setup)),
                            );
                          } else {
                            security.clearPasscode();
                          }
                        },
                      ),
                      if (security.isPasscodeEnabled) ...[
                        _divider(isDark),
                        _buildListTile(
                          context: context,
                          icon: LucideIcons.key,
                          title: 'Change Passcode',
                          subtitle: 'Create a new secure app passcode',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const PasscodeScreen(
                                      mode: PasscodeMode.enterCurrentToChange)),
                            );
                          },
                        ),
                        _divider(isDark),
                        SwitchListTile(
                          activeThumbColor: AppColors.primary,
                          activeTrackColor:
                              AppColors.primary.withValues(alpha: 0.38),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSizes.lg, vertical: AppSizes.xs),
                          secondary: _iconTile(
                            isDark: isDark,
                            background: AppColors.info.withValues(
                              alpha: isDark ? 0.2 : 0.1,
                            ),
                            child: Icon(Icons.fingerprint,
                                color: isDark
                                    ? AppColors.infoLight
                                    : AppColors.info,
                                size: 20),
                          ),
                          title: Text('Unlock with Biometrics',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                color:
                                    isDark ? Colors.white : AppColors.textDark,
                              )),
                          value: security.isBiometricsEnabled,
                          onChanged: security.isAuthenticating
                              ? null
                              : (value) async {
                                  final changed = await security
                                      .setBiometricsEnabled(value);
                                  if (!changed && context.mounted) {
                                    SnackBarUtils.showError(security
                                            .biometricError ??
                                        'Unable to enable biometrics. Try again.');
                                  }
                                },
                        ),
                      ],
                    ]);
                  },
                ),
                const SizedBox(height: AppSizes.xxl),
                _sectionLabel(
                  context,
                  'Support & About',
                  LucideIcons.helpCircle,
                ),
                const SizedBox(height: AppSizes.md),
                _card(context, [
                  _buildListTile(
                    context: context,
                    icon: LucideIcons.shieldCheck,
                    title: 'Advertising Attribution',
                    subtitle: 'Review or change your optional Meta consent',
                    iconColor: AppColors.primary,
                    iconBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.1),
                    onTap: _manageAttributionConsent,
                  ),
                  _divider(isDark),
                  _buildListTile(
                    context: context,
                    icon: LucideIcons.star,
                    title: 'Rate the App',
                    subtitle: 'Share your experience on the Play Store',
                    iconColor: AppColors.warning,
                    iconBackgroundColor:
                        AppColors.warning.withValues(alpha: 0.12),
                    onTap: _openPlayStore,
                  ),
                  _divider(isDark),
                  _buildListTile(
                    context: context,
                    icon: LucideIcons.userX,
                    title: 'Request Account Deletion',
                    subtitle:
                        'Delete your account and associated personal data',
                    iconColor: AppColors.error,
                    iconBackgroundColor: AppColors.error.withValues(alpha: 0.1),
                    onTap: _requestAccountDeletion,
                  ),
                ]),
                const SizedBox(height: AppSizes.xl),
                _buildVersionFooter(isDark),
                const SizedBox(height: AppSizes.xxl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _manageAttributionConsent() async {
    final choice = await MetaAttributionService.getConsent();
    if (!mounted) return;
    final selected = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Advertising attribution'),
        content: Text(choice == null
            ? 'If enabled for this app release, Meta can measure app installs and launches and receive related app event and device information, including the Android Advertising ID when available. Attribution is off by default until Sherize enables it for an approved release.'
            : 'Your current choice is ${choice ? 'Allow' : 'Decline'}. If enabled for this app release, Meta can measure app installs and launches and receive related app event and device information. You can change this choice at any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    try {
      await MetaAttributionService.setConsent(selected);
      if (mounted) SnackBarUtils.showSuccess('Attribution preference saved');
    } catch (_) {
      if (mounted) {
        SnackBarUtils.showError('Could not save attribution preference');
      }
    }
  }

  Widget _buildSettingsIntro(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              boxShadow: AppDecorations.primaryShadow(alpha: 0.2),
            ),
            child: const Icon(
              LucideIcons.sliders,
              color: Colors.white,
              size: 23,
            ),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Make Sherize yours',
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.textDark,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manage security, privacy and app preferences.',
                  style: TextStyle(
                    color: isDark ? Colors.white60 : AppColors.textMuted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVersionFooter(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.lg,
        vertical: AppSizes.md,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.035)
            : AppColors.surfaceVariant.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSizes.radiusSm),
            ),
            child: const Icon(
              LucideIcons.sparkles,
              size: 16,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: AppSizes.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.appName,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white70 : AppColors.textDark,
                ),
              ),
              Text(
                'Version ${AppConstants.appVersion}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.white38 : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: AppSizes.xs),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: isDark ? AppColors.primaryLight : AppColors.primary,
          ),
          const SizedBox(width: AppSizes.sm),
          Text(
            text.toUpperCase(),
            style: TextStyle(
              color: isDark ? Colors.white60 : AppColors.textLabel,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(bool isDark) {
    return Divider(
      height: 1,
      indent: AppSizes.lg + 40 + AppSizes.base,
      endIndent: AppSizes.lg,
      color: isDark
          ? Colors.white.withValues(alpha: 0.06)
          : AppColors.border.withValues(alpha: 0.5),
    );
  }

  Widget _iconTile({
    required bool isDark,
    required Widget child,
    Color? background,
  }) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background ??
            (isDark
                ? Colors.white.withValues(alpha: 0.05)
                : AppColors.surfaceVariant),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppColors.border.withValues(alpha: 0.45),
        ),
      ),
      child: child,
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppSizes.radiusXl);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: isDark ? null : AppDecorations.shadowMd,
      ),
      // Material (instead of a decorated Container) so tile ripples are visible.
      child: Material(
        color: Theme.of(context).cardColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.75),
          ),
        ),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildListTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    Color? iconColor,
    Color? iconBackgroundColor,
    String? subtitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSizes.lg, vertical: AppSizes.xs),
      leading: _iconTile(
        isDark: isDark,
        background: iconBackgroundColor,
        child: Icon(icon,
            color: iconColor ?? (isDark ? Colors.white70 : AppColors.textDark),
            size: 20),
      ),
      title: Text(title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 16,
            color: isDark ? Colors.white : AppColors.textDark,
          )),
      subtitle: subtitle != null
          ? Text(subtitle,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white54 : AppColors.textMuted,
                height: 1.35,
              ))
          : null,
      trailing: Icon(
        LucideIcons.chevronRight,
        color: isDark ? Colors.white38 : AppColors.textLight,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
