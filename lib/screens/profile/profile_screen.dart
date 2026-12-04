import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../services/auth_service.dart';
import '../../services/platform_settings_service.dart';
import '../../routes.dart';
import '../../widgets/custom_button.dart';
import 'profile_information_screen.dart';

const double _kCompactWidth = 360;

extension _ThemeX on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

BoxDecoration _cardDecoration(BuildContext context) {
  final isDark = context.isDark;
  return BoxDecoration(
    color: Theme.of(context).cardColor,
    borderRadius: BorderRadius.circular(AppSizes.radiusXl),
    border: Border.all(
      color: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : AppColors.border.withValues(alpha: 0.7),
    ),
    boxShadow: isDark ? null : AppDecorations.shadowMd,
  );
}

void _open(BuildContext context, String route) =>
    Navigator.pushNamed(context, route);

// ─── Data ──────────────────────────────────────────────────────

class _KycInfo {
  const _KycInfo(this.label, this.color);

  final String label;
  final Color color;

  bool get isVerified => label == 'Verified';
  bool get isRejected => label == 'Rejected';

  factory _KycInfo.fromStatus(String raw) {
    switch (raw.toLowerCase()) {
      case 'submitted':
      case 'under review':
        return const _KycInfo('Under Review', AppColors.info);
      case 'approved':
      case 'verified':
        return const _KycInfo('Verified', AppColors.success);
      case 'rejected':
        return const _KycInfo('Rejected', AppColors.error);
      default:
        return const _KycInfo('KYC Pending', AppColors.warning);
    }
  }
}

class _ProfileData {
  _ProfileData(
    this.raw, {
    String? authPhone,
    DateTime? authCreatedAt,
  }) {
    name = _text(['fullName', 'name'], 'No Name');
    phone = _text(['phone', 'phoneNumber'], authPhone ?? 'No Phone');
    imageUrl = _text(['profileImage', 'profileImageUrl', 'avatar_url'], '');
    kyc = _KycInfo.fromStatus(_text(['kycStatus', 'kyc_status'], 'pending'));
    earnings = _toNum(
        raw['walletBalance'] ?? raw['total_earnings'] ?? raw['earnings']);
    initial = name.isNotEmpty ? name.characters.first.toUpperCase() : 'U';

    final id = (raw['employeeId'] ?? '').toString().trim();
    employeeId = id.isNotEmpty ? id : (raw['workerId'] ?? '').toString().trim();
    joinedDate = _formatJoinedDate(
      raw['createdAt'] ?? raw['joinedAt'] ?? raw['joinedDate'],
      authCreatedAt,
    );
  }

  final Map<String, dynamic> raw;
  late final String name;
  late final String phone;
  late final String imageUrl;
  late final String employeeId;
  late final String joinedDate;
  late final String initial;
  late final _KycInfo kyc;
  late final num earnings;

  /// Value for [key], or 'Not set' when missing.
  String field(String key) => (raw[key] ?? 'Not set').toString();

  /// First non-null value among [keys], falling back to [fallback].
  String _text(List<String> keys, String fallback) {
    for (final key in keys) {
      final value = raw[key];
      if (value != null) return value.toString();
    }
    return fallback;
  }

  static num _toNum(Object? value) =>
      value is num ? value : num.tryParse('${value ?? ''}') ?? 0;

  static String _formatJoinedDate(Object? value, DateTime? fallback) {
    DateTime? date;
    if (value is Timestamp) {
      date = value.toDate();
    } else if (value is DateTime) {
      date = value;
    } else if (value is String) {
      date = DateTime.tryParse(value);
    }
    date ??= fallback;
    if (date == null) return 'Joined date unavailable';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final localDate = date.toLocal();
    return 'Joined  •  ${localDate.day} ${months[localDate.month - 1]} '
        '${localDate.year}';
  }
}

// ─── Screen ────────────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  User? _user;
  Future<DocumentSnapshot<Map<String, dynamic>>>? _profileFuture;

  @override
  void initState() {
    super.initState();
    _user = FirebaseAuth.instance.currentUser;
    // Cached so rebuilds (theme, rotation, text scale) don't refetch.
    _profileFuture = _user == null
        ? null
        : FirebaseFirestore.instance.collection('users').doc(_user!.uid).get();
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => const _LogoutDialog(),
    );
    if (confirm != true || !mounted) return;

    await Provider.of<AuthService>(context, listen: false).logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final future = _profileFuture;
    if (future == null) {
      return const Scaffold(body: Center(child: Text('User not logged in.')));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final profile = _ProfileData(
            snapshot.data?.data() ?? const {},
            authPhone: _user?.phoneNumber,
            authCreatedAt: _user?.metadata.creationTime,
          );
          return _ProfileBody(profile: profile, onLogout: _handleLogout);
        },
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({required this.profile, required this.onLogout});

  final _ProfileData profile;
  final VoidCallback onLogout;

  void _openInfo(
    BuildContext context, {
    required String title,
    required IconData icon,
    required List<ProfileInformationItem> items,
    bool showTaskHistory = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileInformationScreen(
          title: title,
          icon: icon,
          showTaskHistory: showTaskHistory,
          items: items,
        ),
      ),
    );
  }

  List<ProfileInformationItem> _personalItems() => [
        ProfileInformationItem(
            icon: LucideIcons.user, label: 'Name', value: profile.name),
        ProfileInformationItem(
            icon: LucideIcons.hash,
            label: 'Employee ID',
            value: profile.employeeId.isNotEmpty ? profile.employeeId : 'N/A'),
        ProfileInformationItem(
            icon: LucideIcons.phone, label: 'Phone', value: profile.phone),
        ProfileInformationItem(
            icon: LucideIcons.users,
            label: 'Gender',
            value: profile.field('gender')),
        ProfileInformationItem(
            icon: LucideIcons.calendar,
            label: 'DOB',
            value: profile.field('dateOfBirth')),
        ProfileInformationItem(
            icon: LucideIcons.mapPin,
            label: 'City',
            value: profile.field('city')),
      ];

  List<ProfileInformationItem> _workItems() => [
        ProfileInformationItem(
            icon: LucideIcons.languages,
            label: 'Language',
            value: profile.field('language')),
        ProfileInformationItem(
            icon: LucideIcons.graduationCap,
            label: 'Education',
            value: profile.field('education')),
        ProfileInformationItem(
            icon: LucideIcons.briefcase,
            label: 'Experience',
            value: profile.field('experience')),
      ];

  @override
  Widget build(BuildContext context) {
    final kyc = profile.kyc;
    final hPad = MediaQuery.sizeOf(context).width < _kCompactWidth
        ? AppSizes.base
        : AppSizes.screenPaddingH;

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        ProfileHeader(
          userName: profile.name,
          employeeId: profile.employeeId,
          phone: profile.phone,
          initial: profile.initial,
          profileImageUrl: profile.imageUrl,
          joinedDate: profile.joinedDate,
          kycStatus: kyc.label,
          kycColor: kyc.color,
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, AppSizes.xl, hPad, AppSizes.xxxl),
          sliver: SliverList.list(
            children: [
              _EarningsStat(earnings: profile.earnings),
              if (!kyc.isVerified) ...[
                const SizedBox(height: AppSizes.md),
                _KycBanner(kyc: kyc),
                const SizedBox(height: AppSizes.xxl),
              ],
              _SectionCard(
                title: 'Personal & Work Information',
                dividerIndent: 76,
                children: [
                  _ProfileCategoryTile(
                    icon: LucideIcons.user,
                    title: 'Personal Details',
                    onTap: () => _openInfo(
                      context,
                      title: 'Personal Information',
                      icon: LucideIcons.user,
                      items: _personalItems(),
                    ),
                  ),
                  _ProfileCategoryTile(
                    icon: LucideIcons.briefcase,
                    title: 'Work Information',
                    onTap: () => _openInfo(
                      context,
                      title: 'Work Information',
                      icon: LucideIcons.briefcase,
                      showTaskHistory: true,
                      items: _workItems(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
              _SectionCard(
                title: 'Payment',
                children: [
                  _ActionRow(
                    icon: LucideIcons.landmark,
                    label: 'Bank / UPI Details',
                    color: AppColors.primary,
                    onTap: () => _open(context, AppRoutes.bankDetails),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
              _SectionCard(
                title: 'Account',
                children: [
                  _ActionRow(
                    icon: LucideIcons.shieldCheck,
                    label: 'KYC Verification',
                    color: kyc.color,
                    onTap: () => _open(context, AppRoutes.kyc),
                  ),
                  _ActionRow(
                    icon: LucideIcons.settings,
                    label: 'Settings',
                    color: AppColors.primary,
                    onTap: () => _open(context, AppRoutes.settings),
                  ),
                  _ActionRow(
                    icon: LucideIcons.bell,
                    label: 'Notifications',
                    color: AppColors.info,
                    onTap: () => _open(context, AppRoutes.notifications),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
              _SectionCard(
                title: 'Support & About',
                children: [
                  _ActionRow(
                    icon: LucideIcons.helpCircle,
                    label: 'Help & Support',
                    color: AppColors.primary,
                    onTap: () => _open(context, AppRoutes.contactUs),
                  ),
                  _ActionRow(
                    icon: LucideIcons.messageSquare,
                    label: 'FAQs',
                    color: AppColors.success,
                    onTap: () => _open(context, AppRoutes.faqs),
                  ),
                  _ActionRow(
                    icon: LucideIcons.shield,
                    label: 'Privacy Policy',
                    color: AppColors.info,
                    onTap: () => _open(context, AppRoutes.privacyPolicy),
                  ),
                  _ActionRow(
                    icon: LucideIcons.fileText,
                    label: 'Terms of Service',
                    color: AppColors.accent,
                    onTap: () => _open(context, AppRoutes.termsOfService),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
              _SectionCard(
                children: [
                  _ActionRow(
                    icon: LucideIcons.logOut,
                    label: 'Logout',
                    color: AppColors.error,
                    isDestructive: true,
                    onTap: onLogout,
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.xl),
              const _VersionFooter(),
              const SizedBox(height: AppSizes.xxxl),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Logout dialog ─────────────────────────────────────────────

class _LogoutDialog extends StatelessWidget {
  const _LogoutDialog();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(LucideIcons.logOut,
                      color: AppColors.error, size: 22),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.lg),
            Text(
              'Logout',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : AppColors.textDark,
              ),
            ),
            const SizedBox(height: AppSizes.sm),
            Text(
              'Are you sure you want to log out?',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: isDark ? Colors.white54 : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: AppSizes.xl),
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    label: 'Cancel',
                    variant: CustomButtonVariant.outlined,
                    height: 44,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: AppSizes.md),
                Expanded(
                  child: CustomButton(
                    label: 'Logout',
                    variant: CustomButtonVariant.danger,
                    height: 44,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Body widgets ──────────────────────────────────────────────

/// Rebuilds only when the earnings flag changes.
class _EarningsStat extends StatelessWidget {
  const _EarningsStat({required this.earnings});

  final num earnings;

  @override
  Widget build(BuildContext context) {
    final enabled = context.select<PlatformSettingsService, bool>(
      (settings) => settings.earningsSystemEnabled,
    );
    if (!enabled) return const SizedBox.shrink();

    return SizedBox(
      width: double.infinity,
      child: _StatMini(
        icon: LucideIcons.banknote,
        label: 'Earnings',
        value: '₹${earnings.toStringAsFixed(0)}',
        color: AppColors.success,
      ),
    );
  }
}

class _KycBanner extends StatelessWidget {
  const _KycBanner({required this.kyc});

  final _KycInfo kyc;

  @override
  Widget build(BuildContext context) {
    final color = kyc.color;
    final IconData icon = kyc.isVerified
        ? LucideIcons.checkCircle2
        : kyc.isRejected
            ? LucideIcons.xCircle
            : LucideIcons.clock;
    final title = kyc.isVerified
        ? 'KYC Verified'
        : kyc.isRejected
            ? 'KYC Rejected'
            : 'KYC Pending';
    final subtitle = kyc.isVerified
        ? 'Your identity has been verified'
        : kyc.isRejected
            ? 'Resubmit your documents to get verified'
            : 'Complete verification to unlock payouts';

    return Material(
      color: color.withValues(alpha: 0.1),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        side: BorderSide(color: color.withValues(alpha: 0.25)),
      ),
      child: InkWell(
        onTap: () => _open(context, AppRoutes.kyc),
        splashColor: color.withValues(alpha: 0.12),
        highlightColor: color.withValues(alpha: 0.06),
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.base),
          child: Row(
            children: [
              _GradientIconBox(
                icon: icon,
                color: color,
                iconSize: 21,
                startAlpha: 0.28,
                endAlpha: 0.10,
              ),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: AppSizes.xs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color.withValues(alpha: 0.85),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSizes.sm),
              _ChevronBadge(
                background: color.withValues(alpha: 0.14),
                iconColor: color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionFooter extends StatelessWidget {
  const _VersionFooter();

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Center(
      child: Column(
        children: [
          Text(
            AppConstants.appName,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white38 : AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Version ${AppConstants.appVersion}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white24 : AppColors.textPlaceholder,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Shared building blocks ────────────────────────────────────

/// Titled, rounded card that lays out [children] separated by dividers.
/// An empty/null [title] renders the card without a header.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    this.title,
    required this.children,
    this.dividerIndent = 68,
  });

  final String? title;
  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final heading = title?.trim() ?? '';
    final dividerColor = Theme.of(context).dividerColor.withValues(alpha: 0.1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (heading.isNotEmpty) ...[
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                ),
              ),
              const SizedBox(width: AppSizes.sm),
              Text(
                title!,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: isDark ? Colors.white : AppColors.textDark,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                    ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.md),
        ],
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: _cardDecoration(context),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  children[i],
                  if (i < children.length - 1)
                    Divider(
                      height: 1,
                      indent: dividerIndent,
                      endIndent: AppSizes.base,
                      color: dividerColor,
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GradientIconBox extends StatelessWidget {
  const _GradientIconBox({
    required this.icon,
    required this.color,
    this.iconSize = 19,
    this.startAlpha = 0.22,
    this.endAlpha = 0.08,
  });

  final IconData icon;
  final Color color;
  final double iconSize;
  final double startAlpha;
  final double endAlpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: startAlpha),
            color.withValues(alpha: endAlpha),
          ],
        ),
      ),
      child: Icon(icon, color: color, size: iconSize),
    );
  }
}

class _ChevronBadge extends StatelessWidget {
  const _ChevronBadge({required this.background, required this.iconColor});

  final Color background;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(shape: BoxShape.circle, color: background),
      child: Icon(LucideIcons.chevronRight, size: 16, color: iconColor),
    );
  }
}

class _ProfileCategoryTile extends StatelessWidget {
  const _ProfileCategoryTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.base),
        child: Row(
          children: [
            _GradientIconBox(icon: icon, color: AppColors.primary),
            const SizedBox(width: AppSizes.md),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: context.isDark ? Colors.white : AppColors.textDark,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            const SizedBox(width: AppSizes.sm),
            _ChevronBadge(
              background: AppColors.primary.withValues(alpha: 0.08),
              iconColor: AppColors.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.color,
    this.isDestructive = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool isDestructive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final badgeBase =
        isDestructive ? color : (isDark ? Colors.white : AppColors.textMuted);

    return InkWell(
      onTap: onTap,
      splashColor: color.withValues(alpha: 0.08),
      highlightColor: color.withValues(alpha: 0.04),
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.base),
        child: Row(
          children: [
            _GradientIconBox(icon: icon, color: color),
            const SizedBox(width: AppSizes.md),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isDestructive
                          ? color
                          : (isDark ? Colors.white : AppColors.textDark),
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            _ChevronBadge(
              background: badgeBase.withValues(alpha: 0.08),
              iconColor: isDestructive
                  ? color
                  : (isDark ? Colors.white38 : AppColors.textPlaceholder),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatMini extends StatelessWidget {
  const _StatMini({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      constraints: const BoxConstraints(minHeight: 124),
      clipBehavior: Clip.antiAlias,
      decoration: _cardDecoration(context),
      child: Stack(
        children: [
          Positioned(
            right: -24,
            top: -24,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: isDark ? 0.14 : 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSizes.base),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: AppDecorations.iconBox(color: color),
                  child: Icon(icon, size: 19, color: color),
                ),
                const SizedBox(height: AppSizes.md),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: isDark ? Colors.white38 : AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Header ────────────────────────────────────────────────────

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.userName,
    required this.employeeId,
    required this.phone,
    required this.initial,
    required this.profileImageUrl,
    required this.joinedDate,
    required this.kycStatus,
    required this.kycColor,
  });

  final String userName;
  final String employeeId;
  final String phone;
  final String initial;
  final String profileImageUrl;
  final String joinedDate;
  final String kycStatus;
  final Color kycColor;

  static const double _toolbarHeight = 72;
  static const double _lowerHeaderHeight = 64;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < _kCompactWidth;
    final horizontalPadding =
        compact ? AppSizes.base : AppSizes.screenPaddingH;
    final cardHorizontalInset = compact ? AppSizes.sm : AppSizes.md;
    final topInset = MediaQuery.paddingOf(context).top;

    // Card grows with the user's text scale so content never clips.
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14)
        .clamp(1.0, 2.0)
        .toDouble();
    final profileCardHeight = 176.0 + ((textScale - 1) * 56);
    final headerCardOverlap = profileCardHeight * 0.40;
    final bodyCardHeight = profileCardHeight * 0.60;
    final headerHeight = topInset + _toolbarHeight + _lowerHeaderHeight;

    return SliverToBoxAdapter(
      child: SizedBox(
        height: headerHeight + bodyCardHeight,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            _HeaderBackground(
              height: headerHeight,
              topInset: topInset,
              horizontalPadding: horizontalPadding,
            ),
            Positioned(
              left: cardHorizontalInset,
              right: cardHorizontalInset,
              top: headerHeight - headerCardOverlap,
              height: profileCardHeight,
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppSizes.radiusXl),
                  border: Border.all(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [
                                AppColors.primary.withValues(alpha: 0.07),
                                AppColors.primary.withValues(alpha: 0),
                              ],
                              stops: const [0, 0.62],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -44,
                      top: -58,
                      child: IgnorePointer(
                        child: Container(
                          width: 164,
                          height: 164,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.05),
                              width: 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      top: -34,
                      child: IgnorePointer(
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.primary.withValues(alpha: 0.03),
                              width: 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      top: 54,
                      child: IgnorePointer(
                        child: Column(
                          children: [
                            for (var row = 0; row < 4; row++)
                              Row(
                                children: [
                                  for (var column = 0; column < 6; column++)
                                    Container(
                                      width: 3,
                                      height: 3,
                                      margin: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withValues(
                                          alpha: 0.04 + (column * 0.004),
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      right: -16,
                      bottom: -20,
                      child: IgnorePointer(
                        child: Icon(
                          LucideIcons.contact,
                          size: 112,
                          color: AppColors.primary.withValues(alpha: 0.045),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        compact ? AppSizes.md : AppSizes.base,
                        (compact ? AppSizes.md : AppSizes.base) + AppSizes.base,
                        compact ? AppSizes.md : AppSizes.base,
                        compact ? AppSizes.md : AppSizes.base,
                      ),
                      child: Row(
                        children: [
                          _ProfileAvatar(
                            size: compact ? 78 : 86,
                            initial: initial,
                            imageUrl: profileImageUrl,
                          ),
                          const SizedBox(width: AppSizes.base),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  userName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    color: AppColors.textDark,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: AppSizes.xs),
                                if (employeeId.isEmpty)
                                  Text(
                                    'Employee ID not assigned',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.textMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSizes.sm,
                                      vertical: AppSizes.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primarySoft,
                                      borderRadius: BorderRadius.circular(
                                        AppSizes.radiusRound,
                                      ),
                                      border: Border.all(
                                        color: AppColors.primary
                                            .withValues(alpha: 0.14),
                                      ),
                                    ),
                                    child: Text(
                                      'Employee ID  •  $employeeId',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.primaryDark,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: AppSizes.sm),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      LucideIcons.calendarDays,
                                      size: 13,
                                      color: AppColors.textMuted,
                                    ),
                                    const SizedBox(width: AppSizes.xs),
                                    Flexible(
                                      child: Text(
                                        joinedDate,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: AppColors.textMuted,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: AppSizes.md,
                      left: AppSizes.md,
                      child: _ProfileContactPill(
                        icon: LucideIcons.phone,
                        value: phone,
                        maxWidth: compact ? 144 : 184,
                        minHeight: 26,
                      ),
                    ),
                    Positioned(
                      top: AppSizes.md,
                      right: AppSizes.md,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: compact ? 116 : 144,
                        ),
                        child: _KycBadge(
                          status: kycStatus,
                          color: kycColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderBackground extends StatelessWidget {
  const _HeaderBackground({
    required this.height,
    required this.topInset,
    required this.horizontalPadding,
  });

  final double height;
  final double topInset;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: context.isDark
            ? AppDecorations.darkGradient
            : AppDecorations.primaryGradient,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(AppSizes.radiusXxl),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -48,
            top: -42,
            child: _DecorCircle(
              color: AppColors.primaryLight.withValues(alpha: 0.16),
            ),
          ),
          Positioned(
            left: -58,
            bottom: -92,
            child: _DecorCircle(
              color: AppColors.violet.withValues(alpha: 0.14),
            ),
          ),
          Positioned(
            left: horizontalPadding,
            right: horizontalPadding,
            top: topInset,
            height: ProfileHeader._toolbarHeight,
            child: Row(
              children: [
                if (Navigator.canPop(context)) ...[
                  _HeaderIconButton(
                    label: 'Back',
                    icon: LucideIcons.arrowLeft,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  const SizedBox(width: AppSizes.sm),
                ],
                Expanded(
                  child: Text(
                    'Profile',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => _open(context, AppRoutes.editProfile),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    minimumSize: const Size(0, 36),
                    padding:
                        const EdgeInsets.symmetric(horizontal: AppSizes.md),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                  child: const Text(
                    'Edit Profile',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DecorCircle extends StatelessWidget {
  const _DecorCircle({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 170,
      height: 170,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  const _ProfileAvatar({
    required this.size,
    required this.initial,
    required this.imageUrl,
  });

  final double size;
  final String initial;
  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppDecorations.primaryLightGradient,
      ),
      child: Center(
        child: Text(
          initial,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 26,
              ),
        ),
      ),
    );

    return Semantics(
      label: 'Profile photo',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.68),
            width: 1.25,
          ),
        ),
        child: ClipOval(
          child: imageUrl.isEmpty
              ? fallback
              : Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  cacheWidth:
                      (86 * MediaQuery.devicePixelRatioOf(context)).round(),
                  frameBuilder: (_, child, frame, loaded) =>
                      loaded || frame != null ? child : fallback,
                  errorBuilder: (_, __, ___) => fallback,
                ),
        ),
      ),
    );
  }
}

class _ProfileContactPill extends StatelessWidget {
  const _ProfileContactPill({
    required this.icon,
    required this.value,
    required this.maxWidth,
    required this.minHeight,
  });

  final IconData icon;
  final String value;
  final double maxWidth;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: maxWidth,
        minHeight: minHeight,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(5, 2, AppSizes.sm, 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.10),
              AppColors.primary.withValues(alpha: 0.04),
            ],
          ),
          borderRadius: BorderRadius.circular(AppSizes.radiusRound),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: minHeight - 8,
              height: minHeight - 8,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: minHeight == 26 ? 11 : 12,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KycBadge extends StatelessWidget {
  const _KycBadge({required this.status, required this.color});

  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 26),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppSizes.radiusRound),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            status == 'Verified' ? LucideIcons.badgeCheck : LucideIcons.shield,
            size: 13,
            color: color,
          ),
          const SizedBox(width: AppSizes.xs),
          Flexible(
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Material(
            color: Colors.white.withValues(alpha: 0.14),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSizes.radiusMd),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: InkWell(
              onTap: onTap,
              splashColor: Colors.white.withValues(alpha: 0.18),
              highlightColor: Colors.white.withValues(alpha: 0.08),
              child: Icon(icon, size: 19, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
