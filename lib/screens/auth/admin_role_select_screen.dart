import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../services/auth_service.dart';
import '../dashboard/admin_dashboard_screen.dart';

const String _logoAsset = 'assets/images/sherize_logo.png';
const double _contentMaxWidth = 640;
const Color _white20 = Color(0x33FFFFFF);

final LinearGradient _headerGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.72)],
);

final List<BoxShadow> _headerShadow = [
  BoxShadow(
    color: AppColors.primary.withValues(alpha: 0.25),
    blurRadius: 24,
    offset: const Offset(0, 10),
  ),
];

typedef _ProfileSnapshot = DocumentSnapshot<Map<String, dynamic>>;

/// Shown right after an admin signs in. An admin may hold several roles; here
/// they pick which one to work as. Roles they hold open the dashboard scoped to
/// that role; roles they do not hold remain disabled.
///
/// Note: this gates the UI only. Firestore rules + Cloud Functions still
/// enforce the admin's PRIMARY role claim, so a non-super admin switching into
/// a secondary role sees that role's screen but data-layer writes for it are
/// still governed by their primary claim. Making secondary roles fully
/// privileged at the data layer requires expanding custom claims + rules.
class AdminRoleSelectScreen extends StatefulWidget {
  const AdminRoleSelectScreen({super.key, this.auth, this.firestore});

  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;

  @override
  State<AdminRoleSelectScreen> createState() => _AdminRoleSelectScreenState();
}

class _AdminRoleSelectScreenState extends State<AdminRoleSelectScreen> {
  static const List<_RoleOption> _roles = [
    _RoleOption(
      role: 'super_admin',
      label: 'Super Admin',
      description: 'Full platform access',
      icon: LucideIcons.shieldCheck,
      color: AppColors.primary,
    ),
    _RoleOption(
      role: 'task_review_admin',
      label: 'Task Reviewer',
      description: 'Approve or reject task submissions',
      icon: LucideIcons.checkSquare,
      color: AppColors.success,
    ),
    _RoleOption(
      role: 'kyc_admin',
      label: 'KYC & Withdrawals Admin',
      description: 'Review KYC and process payouts',
      icon: LucideIcons.fileCheck,
      color: AppColors.warning,
    ),
    _RoleOption(
      role: 'support_admin',
      label: 'Support Admin',
      description: 'Resolve tickets and live chats',
      icon: LucideIcons.helpCircle,
      color: AppColors.info,
    ),
  ];

  /// Null when nobody is signed in.
  late final Future<_ProfileSnapshot>? _profileFuture;
  bool _isOpening = false;

  FirebaseAuth get _auth => widget.auth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      widget.firestore ?? FirebaseFirestore.instance;

  @override
  void initState() {
    super.initState();
    // Fetched once; rebuilds (theme, parent) must not re-query Firestore.
    final user = _auth.currentUser;
    _profileFuture =
        user == null ? null : _firestore.collection('users').doc(user.uid).get();
  }

  Set<String> _rolesOf(Map<String, dynamic> data) {
    final raw = data['roles'];
    if (raw is List && raw.isNotEmpty) {
      return raw.map((e) => e.toString()).toSet();
    }
    final single = data['role']?.toString();
    return single == null ? <String>{} : {single};
  }

  Future<void> _openWorkspace(String role) async {
    if (_isOpening) return;
    final user = _auth.currentUser;
    if (user == null) return;

    _isOpening = true;
    try {
      await AuthService.rememberAdminWorkspace(user.uid, role);
    } catch (_) {
      _isOpening = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save workspace. Please try again.'),
          ),
        );
      }
      return;
    }
    if (!mounted) {
      _isOpening = false;
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AdminDashboardScreen(
          activeRole: role,
          auth: widget.auth,
          firestore: widget.firestore,
        ),
      ),
    );
    _isOpening = false;
  }

  @override
  Widget build(BuildContext context) {
    final future = _profileFuture;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Admin access',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
        automaticallyImplyLeading: false,
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: future == null
          ? const _CenteredMessage('Not signed in.')
          : FutureBuilder<_ProfileSnapshot>(
              future: future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final doc = snapshot.data;
                if (snapshot.hasError || doc == null || !doc.exists) {
                  return const _CenteredMessage(
                    'Failed to load your profile. Please try again.',
                  );
                }
                return _buildContent(context, _rolesOf(doc.data() ?? {}));
              },
            ),
    );
  }

  Widget _buildContent(BuildContext context, Set<String> myRoles) {
    final colors = Theme.of(context).colorScheme;
    // Super admin / admin can operate as any role.
    final isSuper =
        myRoles.contains('super_admin') || myRoles.contains('admin');
    final accessibleCount =
        _roles.where((r) => isSuper || myRoles.contains(r.role)).length;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _contentMaxWidth),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPaddingH,
            AppSizes.sm,
            AppSizes.screenPaddingH,
            AppSizes.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(accessibleCount: accessibleCount),
              const SizedBox(height: 28),
              Text(
                'Select workspace',
                style: TextStyle(
                  color: colors.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose the role you want to work as.',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 13.5,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 18),
              for (final r in _roles)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.md),
                  child: _RoleTile(
                    option: r,
                    hasAccess: isSuper || myRoles.contains(r.role),
                    onTap: () => _openWorkspace(r.role),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Presentational widgets ──────────────────────────────────────────────────

class _Header extends StatelessWidget {
  const _Header({required this.accessibleCount});

  final int accessibleCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: _headerGradient,
        boxShadow: _headerShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ClipRect(
                child: Align(
                  widthFactor: 0.5,
                  heightFactor: 0.5,
                  alignment: const Alignment(-0.1, -0.4),
                  child: Image.asset(
                    _logoAsset,
                    width: 120,
                    height: 120,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sherize',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: const BoxDecoration(
                    color: _white20,
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.shieldCheck,
                        size: 13,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        accessibleCount == 1
                            ? '1 workspace available'
                            : '$accessibleCount workspaces available',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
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

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.option,
    required this.hasAccess,
    required this.onTap,
  });

  final _RoleOption option;
  final bool hasAccess;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = option.color;
    final muted = colors.onSurfaceVariant;

    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasAccess
              ? accent.withValues(alpha: 0.28)
              : colors.outlineVariant,
        ),
      ),
      child: InkWell(
        splashColor: accent.withValues(alpha: 0.08),
        highlightColor: accent.withValues(alpha: 0.04),
        onTap: hasAccess ? onTap : null,
        child: Semantics(
          button: true,
          enabled: hasAccess,
          child: Opacity(
            opacity: hasAccess ? 1 : 0.55,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.md,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: hasAccess
                            ? [
                                accent.withValues(alpha: 0.20),
                                accent.withValues(alpha: 0.08),
                              ]
                            : [
                                muted.withValues(alpha: 0.14),
                                muted.withValues(alpha: 0.06),
                              ],
                      ),
                    ),
                    child: Icon(
                      option.icon,
                      size: 22,
                      color: hasAccess ? accent : muted,
                    ),
                  ),
                  const SizedBox(width: AppSizes.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.label,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                            letterSpacing: 0,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          option.description,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.3,
                            color: muted,
                            letterSpacing: 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hasAccess
                          ? accent.withValues(alpha: 0.12)
                          : muted.withValues(alpha: 0.10),
                    ),
                    child: Icon(
                      hasAccess ? LucideIcons.chevronRight : LucideIcons.lock,
                      size: 16,
                      color: hasAccess ? accent : muted,
                      semanticLabel: hasAccess ? null : 'No access',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenteredMessage extends StatelessWidget {
  const _CenteredMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.xl),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _RoleOption {
  const _RoleOption({
    required this.role,
    required this.label,
    required this.description,
    required this.icon,
    required this.color,
  });

  final String role;
  final String label;
  final String description;
  final IconData icon;
  final Color color;
}
