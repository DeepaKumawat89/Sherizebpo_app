import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../routes.dart';
import '../../services/attendance_location_service.dart';
import '../../services/network_connectivity_service.dart';
import '../../services/platform_settings_service.dart';
import '../../widgets/earnings_card.dart';
import '../../widgets/onboarding_checklist_card.dart';
import '../../widgets/task_summary_card.dart';
import '../jobs/applicant_home_screen.dart';
import '../profile/profile_screen.dart';
import '../tasks/task_list_screen.dart';
import 'widgets/daily_progress_card.dart';

typedef _JsonMap = Map<String, dynamic>;
typedef _DocSnap = DocumentSnapshot<_JsonMap>;
typedef _QuerySnap = QuerySnapshot<_JsonMap>;

const int _tabCount = 3;
const double _compactWidth = 360;

double _horizontalPadding(BuildContext context) =>
    MediaQuery.sizeOf(context).width < _compactWidth
        ? AppSizes.base
        : AppSizes.screenPaddingH;

double _toDouble(Object? value) => value is num ? value.toDouble() : 0.0;

// ═══════════════════════════════════════════════════════════
// DASHBOARD (tab shell + location requirement)
// ═══════════════════════════════════════════════════════════
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.initialTab = 0})
      : assert(initialTab >= 0 && initialTab < _tabCount);

  final int initialTab;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late int _currentTab;
  late final List<bool> _visitedTabs;
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;

  bool _handlingLocation = false;
  bool _requestedLocationPermission = false;
  bool _requestedLocationService = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentTab = widget.initialTab;
    _visitedTabs = List<bool>.generate(_tabCount, (i) => i == _currentTab);
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    if (_currentTab == 0) _fadeCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_handleLocationRequirement());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_handleLocationRequirement(recheck: true));
    }
  }

  // ─── Location ───────────────────────────────────────────────

  Future<void> _handleLocationRequirement({bool recheck = false}) async {
    if (_handlingLocation || !mounted) return;
    _handlingLocation = true;
    final location = context.read<AttendanceLocationService>();
    try {
      var readiness = location.readiness;
      if (readiness == null || recheck) {
        readiness = await location.checkReadiness();
      }
      if (readiness.ready) return;

      if (!readiness.permissionGranted) {
        if (readiness.permissionBlocked || _requestedLocationPermission) return;
        _requestedLocationPermission = true;
        await location.requestForegroundPermission();
        readiness = location.readiness;
        if (readiness == null || !readiness.permissionGranted) return;
      }

      if (!readiness.serviceEnabled && !_requestedLocationService) {
        _requestedLocationService = true;
        await location.requestDeviceLocationService();
        await location.checkReadiness();
      }
    } catch (error) {
      debugPrint('Unable to check location readiness: $error');
    } finally {
      _handlingLocation = false;
    }
  }

  // ─── Tabs ───────────────────────────────────────────────────

  void _selectTab(int index) {
    if (index == _currentTab) return;
    setState(() {
      _currentTab = index;
      _visitedTabs[index] = true;
      if (index == 0 && _fadeCtrl.value == 0) _fadeCtrl.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context)
            .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
      });
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: IndexedStack(
        index: _currentTab,
        children: [
          _visitedTabs[0]
              ? FadeTransition(
                  opacity: _fadeAnim,
                  child: _HomeTab(
                    uid: user.uid,
                    isActive: _currentTab == 0,
                    onSelectTab: _selectTab,
                  ),
                )
              : const SizedBox.shrink(),
          _visitedTabs[1] ? const TaskListScreen() : const SizedBox.shrink(),
          _visitedTabs[2] ? const ProfileScreen() : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        currentTab: _currentTab,
        onSelect: _selectTab,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// HOME TAB
// ═══════════════════════════════════════════════════════════

/// Owns the Firestore queries so they are created once instead of on every
/// rebuild (which would resubscribe streams and refetch futures).
class _HomeTab extends StatefulWidget {
  const _HomeTab({
    required this.uid,
    required this.isActive,
    required this.onSelectTab,
  });

  final String uid;
  final bool isActive;
  final ValueChanged<int> onSelectTab;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  late Stream<_DocSnap> _userStream;
  late Stream<_DocSnap> _walletStream;
  late Stream<_QuerySnap> _pendingEarningsStream;
  late Stream<_QuerySnap> _approvedSubmissionStream;
  late Future<_QuerySnap> _assignmentsFuture;

  @override
  void initState() {
    super.initState();
    _initQueries();
  }

  @override
  void didUpdateWidget(covariant _HomeTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _initQueries();
    } else if (!oldWidget.isActive && widget.isActive) {
      // Refresh task counts whenever the user returns to Home.
      _assignmentsFuture = _fetchAssignments();
    }
  }

  void _initQueries() {
    final db = FirebaseFirestore.instance;
    final uid = widget.uid;
    _userStream = db.collection('users').doc(uid).snapshots();
    _walletStream = db.collection('worker_wallets').doc(uid).snapshots();
    _pendingEarningsStream = db
        .collection('earnings_pending')
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'pending_admin_approval')
        .limit(30)
        .snapshots();
    _approvedSubmissionStream = db
        .collection('task_submissions')
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: 'approved')
        .limit(1)
        .snapshots();
    _assignmentsFuture = _fetchAssignments();
  }

  Future<_QuerySnap> _fetchAssignments() {
    return FirebaseFirestore.instance
        .collection('task_assignments')
        .where('userId', isEqualTo: widget.uid)
        .limit(50)
        .get();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<_DocSnap>(
      stream: _userStream,
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? <String, dynamic>{};

        // Applicants only see job openings; the task marketplace stays locked
        // until onboardingStatus == 'active'.
        if ((data['onboardingStatus'] ?? '').toString() == 'applicant') {
          return const ApplicantHomeScreen();
        }

        final hasKycData = snapshot.hasData && snapshot.data!.exists;
        final kycStatus = (data['kycStatus'] ?? data['kyc_status'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final canStartWorkSession = !snapshot.hasError &&
            hasKycData &&
            (kycStatus == 'approved' || kycStatus == 'verified');
        final String? startWorkSessionStatus;
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          startWorkSessionStatus = 'Checking KYC status...';
        } else if (snapshot.hasError || !hasKycData) {
          startWorkSessionStatus = 'KYC status is unavailable.';
        } else if (canStartWorkSession) {
          startWorkSessionStatus = null;
        } else if (kycStatus == 'rejected') {
          startWorkSessionStatus = 'KYC was rejected. Update it to start.';
        } else {
          startWorkSessionStatus = 'KYC approval is required to start.';
        }

        return _buildContent(
          context,
          data,
          canStartWorkSession: canStartWorkSession,
          startWorkSessionStatus: startWorkSessionStatus,
        );
      },
    );
  }

  Widget _buildContent(
    BuildContext context,
    _JsonMap data, {
    required bool canStartWorkSession,
    required String? startWorkSessionStatus,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final announcement = context.select<PlatformSettingsService, String>(
      (settings) => settings.announcement,
    );
    final earningsEnabled = context.select<PlatformSettingsService, bool>(
      (settings) => settings.earningsSystemEnabled,
    );
    final hPad = _horizontalPadding(context);
    final primaryEmployeeId = (data['employeeId'] ?? '').toString().trim();
    final employeeId = primaryEmployeeId.isNotEmpty
        ? primaryEmployeeId
        : (data['workerId'] ?? '').toString().trim();

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        _DashboardAppBar(isDark: isDark, employeeId: employeeId),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            hPad,
            AppSizes.xl,
            hPad,
            AppSizes.xxxl,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              DailyProgressCard(
                uid: widget.uid,
                targetHours: 8,
                canStartWorkSession: canStartWorkSession,
                startWorkSessionStatus: startWorkSessionStatus,
              ),
              if (announcement.trim().isNotEmpty)
                _AnnouncementBanner(
                  announcement: announcement,
                  isDark: isDark,
                ),
              if (earningsEnabled) ...[
                _EarningsSection(
                  walletStream: _walletStream,
                  pendingStream: _pendingEarningsStream,
                ),
                const SizedBox(height: AppSizes.xxl),
              ],
              _OnboardingSection(
                data: data,
                submissionStream: _approvedSubmissionStream,
                onSelectTab: widget.onSelectTab,
              ),
              _TaskSummarySection(
                future: _assignmentsFuture,
                onViewAll: () => widget.onSelectTab(1),
              ),
              const SizedBox(height: AppSizes.xxl),
              _QuickActions(
                isDark: isDark,
                earningsEnabled: earningsEnabled,
                onSelectTab: widget.onSelectTab,
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════
// APP BAR
// ═══════════════════════════════════════════════════════════
const List<String> _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class _DashboardAppBar extends StatelessWidget {
  const _DashboardAppBar({required this.isDark, required this.employeeId});

  final bool isDark;
  final String employeeId;

  @override
  Widget build(BuildContext context) {
    final isOnline = context.select<NetworkConnectivityService, bool>(
      (network) => network.isOnline,
    );
    final hPad = _horizontalPadding(context);
    final now = DateTime.now();
    final currentDate =
        '${_weekdays[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}';

    return SliverAppBar(
      pinned: true,
      toolbarHeight: 72,
      automaticallyImplyLeading: false,
      backgroundColor: isDark ? AppColors.secondary : AppColors.primaryDark,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppSizes.radiusXxl),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      flexibleSpace: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isDark
              ? AppDecorations.darkGradient
              : AppDecorations.primaryGradient,
        ),
      ),
      titleSpacing: hPad,
      title: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Dashboard',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                ),
                if (employeeId.isNotEmpty)
                  Text(
                    'Employee ID: $employeeId',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSizes.sm),
          _NetworkStatusPill(isOnline: isOnline),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: _DatePill(date: currentDate, horizontalPadding: hPad),
      ),
    );
  }
}

class _NetworkStatusPill extends StatelessWidget {
  const _NetworkStatusPill({required this.isOnline});

  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    final color = isOnline ? AppColors.success : AppColors.error;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 128),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Semantics(
          label: 'Network status: ${isOnline ? 'Active' : 'Disconnected'}',
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.md,
              vertical: AppSizes.sm,
            ),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              border: Border.all(color: color.withValues(alpha: 0.34)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                const SizedBox(width: AppSizes.xs),
                Text(
                  isOnline ? 'Active' : 'Disconnected',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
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

class _DatePill extends StatelessWidget {
  const _DatePill({required this.date, required this.horizontalPadding});

  final String date;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(
        horizontalPadding,
        0,
        horizontalPadding,
        AppSizes.md,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.base,
        vertical: AppSizes.sm,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppSizes.radiusRound),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.calendarDays, size: 17, color: Colors.white70),
          const SizedBox(width: AppSizes.sm),
          Expanded(
            child: Text(
              date,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// ANNOUNCEMENT
// ═══════════════════════════════════════════════════════════
class _AnnouncementBanner extends StatelessWidget {
  const _AnnouncementBanner({
    required this.announcement,
    required this.isDark,
  });

  final String announcement;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.xl),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: isDark
              ? AppColors.primary.withValues(alpha: 0.24)
              : AppColors.primaryMuted,
        ),
        boxShadow: isDark ? null : AppDecorations.shadowSm,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: AppColors.primary),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.base),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration:
                          AppDecorations.iconBox(color: AppColors.primary),
                      child: const Icon(
                        LucideIcons.megaphone,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppSizes.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Announcement',
                            style: TextStyle(
                              color: isDark
                                  ? AppColors.primaryLight
                                  : AppColors.primaryDark,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              letterSpacing: 0.1,
                            ),
                          ),
                          const SizedBox(height: AppSizes.xs),
                          Text(
                            announcement,
                            style: TextStyle(
                              color:
                                  isDark ? Colors.white70 : AppColors.textBody,
                              height: 1.5,
                              fontSize: 13,
                            ),
                          ),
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
    );
  }
}

// ═══════════════════════════════════════════════════════════
// EARNINGS
// ═══════════════════════════════════════════════════════════
class _EarningsSection extends StatelessWidget {
  const _EarningsSection({
    required this.walletStream,
    required this.pendingStream,
  });

  final Stream<_DocSnap> walletStream;
  final Stream<_QuerySnap> pendingStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<_DocSnap>(
      stream: walletStream,
      builder: (context, walletSnap) {
        final wallet = walletSnap.data;
        final totalEarned = (wallet != null && wallet.exists)
            ? _toDouble(wallet.data()?['balance'])
            : 0.0;

        return StreamBuilder<_QuerySnap>(
          stream: pendingStream,
          builder: (context, pendingSnap) {
            var pendingAmount = 0.0;
            for (final doc in pendingSnap.data?.docs ?? const []) {
              pendingAmount += _toDouble(doc.data()['payout']);
            }

            return EarningsCard(
              totalEarned: totalEarned,
              pendingAmount: pendingAmount,
              onWithdraw: () =>
                  Navigator.pushNamed(context, AppRoutes.earnings),
            );
          },
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// ONBOARDING
// ═══════════════════════════════════════════════════════════
class _OnboardingSection extends StatelessWidget {
  const _OnboardingSection({
    required this.data,
    required this.submissionStream,
    required this.onSelectTab,
  });

  final _JsonMap data;
  final Stream<_QuerySnap> submissionStream;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final kycStatus = (data['kycStatus'] ?? data['kyc_status'] ?? 'pending')
        .toString()
        .toLowerCase();
    final kycDone = kycStatus == 'approved' || kycStatus == 'verified';
    final profileComplete = (data['fullName'] ?? '').toString().isNotEmpty &&
        (data['phone'] ?? data['phoneNumber'] ?? '').toString().isNotEmpty;

    return StreamBuilder<_QuerySnap>(
      stream: submissionStream,
      builder: (context, snapshot) {
        final taskDone = snapshot.hasData && snapshot.data!.docs.isNotEmpty;

        if (profileComplete && kycDone && taskDone) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.xl),
          child: OnboardingChecklistCard(
            isProfileComplete: profileComplete,
            isKycDone: kycDone,
            isFirstTaskDone: taskDone,
            onCompleteProfile: () =>
                Navigator.pushNamed(context, AppRoutes.editProfile),
            onCompleteKyc: () => Navigator.pushNamed(context, AppRoutes.kyc),
            onStartTask: () => onSelectTab(1),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// TASK SUMMARY
// ═══════════════════════════════════════════════════════════
class _TaskSummarySection extends StatelessWidget {
  const _TaskSummarySection({required this.future, required this.onViewAll});

  final Future<_QuerySnap> future;
  final VoidCallback onViewAll;

  static const _activeStatuses = {'in_progress', 'accepted'};
  static const _pendingStatuses = {'pending', 'pending_admin_review'};
  static const _doneStatuses = {'completed', 'approved'};

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_QuerySnap>(
      future: future,
      builder: (context, snap) {
        var active = 0, pending = 0, done = 0;
        for (final doc in snap.data?.docs ?? const []) {
          final status = (doc.data()['status'] ?? '').toString().toLowerCase();
          if (_activeStatuses.contains(status)) {
            active++;
          } else if (_pendingStatuses.contains(status)) {
            pending++;
          } else if (_doneStatuses.contains(status)) {
            done++;
          }
        }

        return TaskSummaryCard(
          activeTasks: active,
          pendingTasks: pending,
          completedTasks: done,
          onViewAll: onViewAll,
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════
// QUICK ACTIONS
// ═══════════════════════════════════════════════════════════
class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.isDark,
    required this.earningsEnabled,
    required this.onSelectTab,
  });

  final bool isDark;
  final bool earningsEnabled;
  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    final cards = <_QuickActionCard>[
      _QuickActionCard(
        icon: LucideIcons.phoneCall,
        label: 'Find Tasks',
        subtitle: 'Browse marketplace',
        gradient: AppDecorations.primaryGradient,
        onTap: () => onSelectTab(1),
      ),
      if (earningsEnabled)
        _QuickActionCard(
          icon: LucideIcons.wallet,
          label: 'Earnings',
          subtitle: 'View balance',
          gradient: AppDecorations.accentGradient,
          onTap: () => Navigator.pushNamed(context, AppRoutes.earnings),
        ),
      _QuickActionCard(
        icon: LucideIcons.shieldCheck,
        label: 'KYC',
        subtitle: 'Verify identity',
        gradient: AppDecorations.warmGradient,
        onTap: () => Navigator.pushNamed(context, AppRoutes.kyc),
      ),
      _QuickActionCard(
        icon: LucideIcons.helpCircle,
        label: 'Help',
        subtitle: 'Get support',
        gradient: AppDecorations.violetGradient,
        onTap: () => Navigator.pushNamed(context, AppRoutes.help),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              ),
            ),
            const SizedBox(width: AppSizes.sm),
            Text(
              'Quick Actions',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: isDark ? Colors.white : AppColors.textDark,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.base),
        LayoutBuilder(
          builder: (context, constraints) {
            final singleColumn = constraints.maxWidth < 330;
            final cardWidth = singleColumn
                ? constraints.maxWidth
                : (constraints.maxWidth - AppSizes.md) / 2;
            return Wrap(
              spacing: AppSizes.md,
              runSpacing: AppSizes.md,
              children: [
                for (final card in cards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.gradient,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Gradient gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = (gradient as LinearGradient).colors.first;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        boxShadow: isDark ? null : AppDecorations.shadowMd,
      ),
      child: Material(
        color: theme.cardColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusXl),
          side: BorderSide(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppColors.border.withValues(alpha: 0.7),
          ),
        ),
        child: InkWell(
          onTap: onTap,
          splashColor: accent.withValues(alpha: 0.10),
          highlightColor: accent.withValues(alpha: 0.05),
          child: Stack(
            children: [
              Positioned(
                right: -26,
                top: -26,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: isDark ? 0.14 : 0.08),
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 142),
                padding: const EdgeInsets.all(AppSizes.base),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: gradient,
                            borderRadius:
                                BorderRadius.circular(AppSizes.radiusLg),
                            boxShadow: [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.30),
                                blurRadius: 14,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Icon(icon, size: 21, color: Colors.white),
                        ),
                        const Spacer(),
                        Icon(
                          LucideIcons.arrowUpRight,
                          size: 18,
                          color: isDark
                              ? Colors.white38
                              : AppColors.textPlaceholder,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSizes.base),
                    Text(
                      label,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: isDark ? Colors.white : AppColors.textDark,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.1,
                      ),
                    ),
                    const SizedBox(height: AppSizes.xs),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDark ? Colors.white54 : AppColors.textMuted,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// BOTTOM NAV
// ═══════════════════════════════════════════════════════════
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.currentTab, required this.onSelect});

  final int currentTab;
  final ValueChanged<int> onSelect;

  static const _items = [
    (LucideIcons.home, 'Home'),
    (LucideIcons.clipboardList, 'Task'),
    (LucideIcons.user, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        height: 72,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSizes.radiusRound),
          boxShadow: [
            BoxShadow(
              color: AppColors.secondary.withValues(alpha: isDark ? 0.28 : 0.14),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.radiusRound),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.colorScheme.surface
                    .withValues(alpha: isDark ? 0.80 : 0.88),
                borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                border: Border.all(
                  color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.88),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(5),
                child: Row(
                  children: [
                    for (var i = 0; i < _items.length; i++)
                      _NavItem(
                        icon: _items[i].$1,
                        label: _items[i].$2,
                        isActive: currentTab == i,
                        onTap: () => onSelect(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.primaryLight : AppColors.primary;
    final inactiveColor = isDark ? Colors.white54 : AppColors.navInactive;
    final color = isActive ? activeColor : inactiveColor;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: isActive
                ? activeColor.withValues(alpha: isDark ? 0.18 : 0.10)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppSizes.radiusRound),
            border: isActive
                ? Border.all(color: activeColor.withValues(alpha: 0.18))
                : null,
          ),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: isActive ? 22 : 21, color: color),
                const SizedBox(height: 4),
                DefaultTextStyle(
                  style: TextStyle(
                    fontSize: 11,
                    height: 1,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w500,
                    color: color,
                  ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// ═══════════════════════════════════════════════════════════
