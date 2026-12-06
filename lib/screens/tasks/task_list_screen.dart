
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../routes.dart';
import '../../services/platform_settings_service.dart';
import '../../services/task_service.dart';
import '../../widgets/shimmer_box.dart';
import '../../widgets/my_task_card.dart';
 
class TaskListScreen extends StatefulWidget {
  const TaskListScreen({Key? key}) : super(key: key);
 
  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}
 
class _TaskListScreenState extends State<TaskListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  User? get user => FirebaseAuth.instance.currentUser;
 
  // Horizontal page padding (tighter on very narrow screens).
  double get _hPad => MediaQuery.sizeOf(context).width < 360
      ? AppSizes.base
      : AppSizes.screenPaddingH;
 
  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }
 
  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }
 
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
 
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Task Marketplace'),
        toolbarHeight: 72,
        backgroundColor:
            isDark ? AppColors.secondary : AppColors.primaryDark,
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
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Container(
            margin: EdgeInsets.fromLTRB(
              _hPad,
              0,
              _hPad,
              AppSizes.md,
            ),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.18),
              ),
            ),
            child: TabBar(
              controller: _tabCtrl,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              dividerColor: Colors.transparent,
              labelColor: AppColors.primary,
              unselectedLabelColor: Colors.white70,
              overlayColor:
                  const WidgetStatePropertyAll<Color>(Colors.transparent),
              labelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              tabs: const [
                Tab(text: 'Available'),
                Tab(text: 'My Tasks'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          _buildAvailableTasks(),
          _buildMyTasks(),
        ],
      ),
    );
  }
 
  Widget _buildAvailableTasks() {
    return Column(
      children: [
        _buildTaskSearchField(),
        Expanded(child: _availableTasksList()),
      ],
    );
  }
 
  // Search bar so workers can jump to a specific task by its Task ID
  // (TSK-XXXX) or title instead of scrolling the whole marketplace.
  Widget _buildTaskSearchField() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final outlineColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : AppColors.border.withValues(alpha: 0.9);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _hPad,
        AppSizes.base,
        _hPad,
        0,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(AppSizes.radiusRound),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _searchQuery = v),
          textInputAction: TextInputAction.search,
          cursorColor: AppColors.primary,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: isDark ? Colors.white : AppColors.textDark,
          ),
          decoration: InputDecoration(
            hintText: 'Search by Task ID',
            hintStyle: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: isDark ? Colors.white38 : AppColors.textPlaceholder,
            ),
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(
                LucideIcons.search,
                size: 19,
                color: AppColors.primary,
              ),
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? Tooltip(
                    message: 'Clear',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                        FocusScope.of(context).unfocus();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(AppSizes.md),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : AppColors.surfaceVariant,
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            LucideIcons.x,
                            size: 14,
                            color: isDark ? Colors.white70 : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSizes.base,
              vertical: AppSizes.base,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              borderSide: BorderSide(color: outlineColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              borderSide: BorderSide(color: outlineColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
          ),
        ),
      ),
    );
  }
 
 
  Widget _availableTasksList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('tasks')
          .where('status', isEqualTo: 'active')
          .where('remainingSlots', isGreaterThan: 0)
          .where('totalLeads', isGreaterThan: 0)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildEmptyState(
            icon: LucideIcons.alertCircle,
            title: 'Unable to load tasks',
            subtitle: 'Check your connection or contact admin.',
            isError: true,
          );
        }
 
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _buildLoadingState();
        }
 
        final q = _searchQuery.trim().toLowerCase();
        final allDocs = snapshot.data?.docs ?? [];
        final docs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          if (data['distributionMode'] == 'individual') return false;
          final maxSlots = ((data['totalSlots'] ?? data['maxSlots'] ?? 1) as num).toInt();
          int acceptedCount = ((data['acceptedCount'] ?? 0) as num).toInt();
          if (acceptedCount >= maxSlots) return false;
          if (q.isEmpty) return true;
          // Match the friendly Task ID (TSK-XXXX), the title, the client name,
          // or the raw document id so any of them finds the task.
          final code = (data['taskCode'] ?? '').toString().toLowerCase();
          final title = (data['title'] ?? '').toString().toLowerCase();
          final client = (data['clientName'] ?? '').toString().toLowerCase();
          return code.contains(q) ||
              title.contains(q) ||
              client.contains(q) ||
              doc.id.toLowerCase().contains(q);
        }).toList();
 
        if (docs.isEmpty) {
          return _searchQuery.trim().isNotEmpty
              ? _buildEmptyState(
                  icon: LucideIcons.search,
                  title: 'No matching tasks',
                  subtitle: 'No available task matches "${_searchQuery.trim()}"',
                )
              : _buildEmptyState(
                  icon: LucideIcons.inbox,
                  title: 'No tasks available',
                  subtitle: 'Check back later for new opportunities',
                );
        }
 
        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            _hPad,
            AppSizes.lg,
            _hPad,
            AppSizes.xxl,
          ),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final taskId = docs[index].id;
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.md),
              child: _AvailableTaskCard(
                taskId: taskId,
                data: data,
                userId: user?.uid ?? '',
                onAccepted: () {
                  SnackBarUtils.showSuccess('Task accepted successfully! 🎉');
                  _tabCtrl.animateTo(1);
                },
              ),
            );
          },
        );
      },
    );
  }
 
  bool _isActiveTask(Map<String, dynamic> data) {
    final status = (data['status'] ?? 'active').toString().toLowerCase();
 
    if (status == 'completed' ||
      status == 'revoked' ||
      status == 'cancelled' ||
      status == 'out_of_tat_processing' ||
        status == 'rejected' ||
        status == 'out_of_tat' ||
        status == 'expired' ||
        status == 'approved') {
      return false;
    }
 
    final now = DateTime.now();
    final tatRaw = data['tatDeadline'];
    if (tatRaw is Timestamp && tatRaw.toDate().isBefore(now)) {
      return false;
    }
    return true;
  }
 
  Widget _buildMyTasks() {
    if (user == null) {
      return _buildEmptyState(
        icon: LucideIcons.logIn,
        title: 'Not logged in',
        subtitle: 'Please sign in to see your tasks',
      );
    }
 
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('task_assignments')
          .where('userId', isEqualTo: user!.uid)
          .where('status', whereIn: ['active', 'in_progress', 'accepted', 'pending', 'assigned', 'pending_admin_review'])
          .limit(100)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildEmptyState(
            icon: LucideIcons.alertCircle,
            title: 'Error loading tasks',
            subtitle: 'Unable to fetch your assigned tasks.',
            isError: true,
          );
        }
 
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return _buildLoadingState();
        }
 
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return _buildEmptyState(
            icon: LucideIcons.clipboardList,
            title: 'No tasks yet',
            subtitle: 'Accept tasks from the marketplace to get started',
          );
        }
 
        final activeDocs = docs
            .where((doc) => _isActiveTask(doc.data() as Map<String, dynamic>))
            .toList();
 
        // Sort active by TAT deadline ascending (most urgent first)
        activeDocs.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aTat = (aData['tatDeadline'] as Timestamp?)?.toDate();
          final bTat = (bData['tatDeadline'] as Timestamp?)?.toDate();
          if (aTat == null && bTat == null) return 0;
          if (aTat == null) return 1;
          if (bTat == null) return -1;
          return aTat.compareTo(bTat);
        });
 
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            _hPad,
            AppSizes.lg,
            _hPad,
            AppSizes.xxl,
          ),
          children: [
            if (activeDocs.isEmpty)
              _buildInlineEmpty(
                icon: LucideIcons.checkCircle2,
                message: 'No active tasks right now — great job! 🎉',
              )
            else
              ...activeDocs.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSizes.base),
                  child: MyTaskCard(
                    key: ValueKey(doc.id),
                    assignmentId: doc.id,
                    data: data,
                  ),
                );
              }),
            const SizedBox(height: AppSizes.xl),
          ],
        );
      },
    );
  }
 
  /// Small inline empty-state placeholder (used inside sections).
  Widget _buildInlineEmpty({required IconData icon, required String message}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.md),
      padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.lg, vertical: AppSizes.xl),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.03)
            : AppColors.primary.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppColors.primary.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isDark ? Colors.white70 : AppColors.textBody,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
 
  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.all(AppSizes.screenPaddingH),
      itemCount: 3,
      itemBuilder: (_, __) => const Padding(
        padding: EdgeInsets.only(bottom: AppSizes.md),
        child: ShimmerCard(height: 160),
      ),
    );
  }
 
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    bool isError = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final Color tone = isError ? AppColors.error : AppColors.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.xxxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: isDark ? 0.10 : 0.07),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: isDark ? 0.18 : 0.13),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 34, color: tone),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.xl),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                    color: isDark ? Colors.white : AppColors.textDark,
                  ),
            ),
            const SizedBox(height: AppSizes.sm),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isDark ? Colors.white54 : AppColors.textMuted,
                    height: 1.45,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
 
class _AvailableTaskCard extends StatefulWidget {
  final String taskId;
  final Map<String, dynamic> data;
  final String userId;
  final VoidCallback? onAccepted;
 
  const _AvailableTaskCard({
    required this.taskId,
    required this.data,
    required this.userId,
    this.onAccepted,
  });
 
  @override
  State<_AvailableTaskCard> createState() => _AvailableTaskCardState();
}
 
class _AvailableTaskCardState extends State<_AvailableTaskCard> {
  String _formatDate(dynamic value) {
    final date = value is Timestamp ? value.toDate().toLocal()
        : value is DateTime ? value.toLocal() : null;
    return date == null ? 'Not recorded'
        : '${DateFormat('dd MMM yyyy, h:mm a').format(date)} ${date.timeZoneName}';
  }
  bool _isAccepting = false;
 
  /// Shows a dialog when the task has no leads available.
  void _showNoLeadsDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        ),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.userX,
                      size: 30,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.lg),
              // Title
              Text(
                'No Leads Available',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : AppColors.textDark,
                    ),
              ),
              const SizedBox(height: AppSizes.sm),
              // Body
              Text(
                'This task currently has no leads to call. Please check back later or choose a different task.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isDark ? Colors.white54 : AppColors.textMuted,
                      height: 1.5,
                    ),
              ),
              const SizedBox(height: AppSizes.xl),
              // Button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    'Got it',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
 
  /// Shows a dialog prompting the worker to complete KYC before they can
  /// accept or start a task.
  void _showKycRequiredDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        ),
        backgroundColor: Theme.of(context).cardColor,
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: AppColors.info.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.shieldCheck,
                      size: 30,
                      color: AppColors.info,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSizes.lg),
              Text(
                'Verify KYC to Start',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: isDark ? Colors.white : AppColors.textDark,
                    ),
              ),
              const SizedBox(height: AppSizes.sm),
              Text(
                'You need an approved KYC before you can accept tasks and start working. Complete your verification to unlock tasks.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isDark ? Colors.white54 : AppColors.textMuted,
                      height: 1.5,
                    ),
              ),
              const SizedBox(height: AppSizes.xl),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                        ),
                      ),
                      child: const Text('Later',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: AppSizes.md),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        Navigator.pushNamed(context, AppRoutes.kyc);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      child: const Text('Verify Now',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
 
  Future<void> _acceptTask() async {
    if (_isAccepting) return;
    setState(() => _isAccepting = true);
 
    try {
      // ── KYC gate: workers must be verified before accepting/starting work ──
      final meSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      final kyc = (meSnap.data()?['kycStatus'] ??
              meSnap.data()?['kyc_status'] ??
              'pending')
          .toString()
          .toLowerCase();
      if (kyc != 'approved' && kyc != 'verified') {
        if (mounted) {
          setState(() => _isAccepting = false);
          _showKycRequiredDialog();
        }
        return;
      }
 
      await TaskService().acceptMarketplaceTask(
        taskId: widget.taskId,
      );
      widget.onAccepted?.call();
    } catch (e) {
      if (mounted) {
        if (e is FirebaseFunctionsException && e.message == 'No leads available') {
          _showNoLeadsDialog();
        } else {
          SnackBarUtils.showError(e.toString());
        }
      }
    } finally {
      if (mounted) setState(() => _isAccepting = false);
    }
  }

  /// Short date for the compact footer (the full date stays in the tooltip).
  String _shortDate(dynamic value) {
    final date = value is Timestamp ? value.toDate().toLocal()
        : value is DateTime ? value.toLocal() : null;
    return date == null
        ? 'Not recorded'
        : DateFormat('dd MMM, h:mm a').format(date);
  }

  /// One cell of the stats strip: big value + small caption.
  Widget _statCell({
    required String value,
    required String label,
    required Color valueColor,
    required bool isDark,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
              color: valueColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: isDark ? Colors.white38 : AppColors.textPlaceholder,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statDivider(bool isDark) => Container(
        width: 1,
        height: 26,
        color: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : AppColors.border.withValues(alpha: 0.9),
      );

  /// Tiny "icon  Label  value" line used in the footer.
  Widget _dateLine({
    required IconData icon,
    required String label,
    required dynamic value,
    required bool isDark,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon,
            size: 12,
            color: isDark ? Colors.white38 : AppColors.textPlaceholder),
        const SizedBox(width: 5),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label  ',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white38 : AppColors.textPlaceholder,
                  ),
                ),
                TextSpan(
                  text: _shortDate(value),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : AppColors.textBody,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, height: 1.2),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final earningsEnabled =
        context.watch<PlatformSettingsService>().earningsSystemEnabled;
    final title = widget.data['title'] ?? 'Untitled Task';
    final payout = (widget.data['payout'] ?? 0).toDouble();
    final totalLeads = ((widget.data['totalLeads'] ?? 0) as num).toInt();
    final totalSlots = ((widget.data['totalSlots'] ?? widget.data['maxSlots'] ?? 1) as num).toInt();
    final accepted = ((widget.data['acceptedCount'] ?? 0) as num).toInt();
    final slots = totalSlots > accepted ? totalSlots - accepted : 1;
    final myQuota = ((totalLeads + slots - 1) ~/ slots).clamp(0, totalLeads);
    final hasTaskCode = (widget.data['taskCode'] ?? '').toString().isNotEmpty;
    final hasClient = widget.data['clientName'] != null;
    final hasPublished = widget.data['publishedAt'] != null;
    final valueColor = isDark ? Colors.white : AppColors.textDark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.border.withValues(alpha: 0.7),
        ),
        boxShadow: isDark ? null : AppDecorations.shadowMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: icon · title + client · payout ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: AppDecorations.primaryGradient,
                  borderRadius: BorderRadius.circular(AppSizes.radiusMd),
                  boxShadow: AppDecorations.primaryShadow(alpha: 0.16),
                ),
                child: const Icon(LucideIcons.phoneCall,
                    size: 20, color: Colors.white),
              ),
              const SizedBox(width: AppSizes.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: valueColor,
                          ),
                    ),
                    if (hasClient)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.building2,
                              size: 12,
                              color: isDark
                                  ? Colors.white38
                                  : AppColors.textPlaceholder,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                widget.data['clientName'],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: isDark
                                          ? Colors.white54
                                          : AppColors.textMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (earningsEnabled) ...[
                const SizedBox(width: AppSizes.sm),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.success.withValues(alpha: 0.15)
                        : AppColors.successBg,
                    borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                  ),
                  child: Text(
                    '₹${payout.toStringAsFixed(0)}',
                    style: TextStyle(
                      color: isDark
                          ? AppColors.successLight
                          : AppColors.successDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),

          // ── Description ──
          Text(
            widget.data['description'] ?? 'No description',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: isDark ? Colors.white70 : AppColors.textBody,
                  height: 1.45,
                ),
          ),
          const SizedBox(height: 12),

          // ── Stats strip: Task ID · Your leads · Slots left ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : AppColors.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppColors.primary.withValues(alpha: 0.10),
              ),
            ),
            child: Row(
              children: [
                if (hasTaskCode) ...[
                  _statCell(
                    value: widget.data['taskCode'].toString(),
                    label: 'Task ID',
                    valueColor: AppColors.primary,
                    isDark: isDark,
                  ),
                  _statDivider(isDark),
                ],
                _statCell(
                  value: '$myQuota',
                  label: myQuota == 1 ? 'Your lead' : 'Your leads',
                  valueColor: valueColor,
                  isDark: isDark,
                ),
                _statDivider(isDark),
                _statCell(
                  value: '$slots',
                  label: slots == 1 ? 'Slot left' : 'Slots left',
                  valueColor: valueColor,
                  isDark: isDark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ── Footer: dates (left) · Accept (right) ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Tooltip(
                  message:
                      'Created: ${_formatDate(widget.data['createdAt'])}'
                      '${hasPublished ? '\nPublished: ${_formatDate(widget.data['publishedAt'])}' : ''}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _dateLine(
                        icon: LucideIcons.calendarPlus,
                        label: 'Created',
                        value: widget.data['createdAt'],
                        isDark: isDark,
                      ),
                      if (hasPublished) ...[
                        const SizedBox(height: 5),
                        _dateLine(
                          icon: LucideIcons.send,
                          label: 'Published',
                          value: widget.data['publishedAt'],
                          isDark: isDark,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.md),
              Container(
                decoration: BoxDecoration(
                  gradient:
                      _isAccepting ? null : AppDecorations.primaryGradient,
                  color: _isAccepting
                      ? (isDark ? Colors.white10 : AppColors.surfaceVariant)
                      : null,
                  borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                  boxShadow: _isAccepting
                      ? null
                      : AppDecorations.primaryShadow(alpha: 0.18),
                ),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                  child: InkWell(
                    onTap: _isAccepting ? null : _acceptTask,
                    borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 12,
                      ),
                      child: _isAccepting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: AppColors.primary))
                          : const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('Accept',
                                    style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700)),
                                SizedBox(width: 6),
                                Icon(LucideIcons.arrowRight,
                                    size: 16, color: Colors.white),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
