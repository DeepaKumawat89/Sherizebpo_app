import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../core/constants/constants.dart';
import '../core/theme/app_decorations.dart';
import '../core/utils/snackbar_utils.dart';
import '../routes.dart';
import '../services/platform_settings_service.dart';
import '../services/task_service.dart';

class MyTaskCard extends StatefulWidget {
  final String assignmentId;
  final Map<String, dynamic> data;

  const MyTaskCard({Key? key, required this.assignmentId, required this.data}) : super(key: key);

  @override
  State<MyTaskCard> createState() => _MyTaskCardState();
}

class _MyTaskCardState extends State<MyTaskCard> {
  Timer? _tatTimer;
  Duration _timeRemaining = Duration.zero;
  bool _isOverdue = false;
  bool _isPreparing = false;

  @override
  void initState() {
    super.initState();
    _initTatTimer();
  }

  void _initTatTimer() {
    final tatDeadlineRaw = widget.data['tatDeadline'];
    if (tatDeadlineRaw == null) return;

    DateTime deadline;
    if (tatDeadlineRaw is Timestamp) {
      deadline = tatDeadlineRaw.toDate();
    } else {
      return;
    }

    _updateRemaining(deadline);
    _tatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _updateRemaining(deadline);
    });
  }

  void _updateRemaining(DateTime deadline) {
    final now = DateTime.now();
    final diff = deadline.difference(now);
    setState(() {
      _timeRemaining = diff.isNegative ? Duration.zero : diff;
      _isOverdue = diff.isNegative;
    });
  }

  @override
  void dispose() {
    _tatTimer?.cancel();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatDate(dynamic value) {
    final date = value is Timestamp ? value.toDate().toLocal()
        : value is DateTime ? value.toLocal() : null;
    return date == null ? 'Not recorded'
        : '${DateFormat('dd MMM yyyy, h:mm a').format(date)} ${date.timeZoneName}';
  }

  Future<void> _prepareAndOpenTask() async {
    if (_isPreparing) return;

    final taskId = widget.data['taskId']?.toString();
    if (taskId == null || taskId.isEmpty) {
      SnackBarUtils.showError('A task is required.');
      return;
    }

    setState(() => _isPreparing = true);
    try {
      final prepared = await TaskService().prepareTaskExecution(
        taskId: taskId,
        assignmentId: widget.assignmentId,
        fallbackScript: widget.data['script']?.toString(),
      );
      if (!mounted) return;

      await Navigator.pushNamed(context, AppRoutes.taskExecution, arguments: {
        'taskId': taskId,
        'assignmentId': widget.assignmentId,
        'payout': widget.data['payout'],
        'script': widget.data['script'],
        'clientName': widget.data['clientName'],
        'tatDeadline': widget.data['tatDeadline'],
        'totalLeads': ((widget.data['totalLeads'] ?? 0) as num).toInt(),
        'preparedExecution': prepared,
      });
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        SnackBarUtils.showError(error.message ?? 'Unable to prepare task.');
      }
    } catch (error) {
      if (mounted) {
        final message = error.toString().replaceFirst(RegExp(r'^(Exception|Bad state):\s*'), '');
        SnackBarUtils.showError(message.isEmpty ? 'Unable to prepare task.' : message);
      }
    } finally {
      if (mounted) setState(() => _isPreparing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final earningsEnabled = context.select<PlatformSettingsService, bool>(
      (settings) => settings.earningsSystemEnabled,
    );
    final title = widget.data['title'] ?? 'Task';
    final status = (widget.data['status'] ?? 'active').toString().toLowerCase();
    final hasTat = widget.data['tatDeadline'] != null;
    final clientName = (widget.data['clientName'] ?? '').toString();

    final bool isActuallyOverdue = _isOverdue || status == 'out_of_tat';

    // Determine TAT color based on time left
    Color tatColor;
    if (isActuallyOverdue) {
      tatColor = AppColors.error;
    } else if (_timeRemaining.inMinutes < 30) {
      tatColor = AppColors.warning;
    } else {
      tatColor = AppColors.success;
    }

    // Only show "Start Working" for active tasks
    final isActive = status == 'active' || status == 'in_progress';

    final timeline = <String, dynamic>{
      widget.data['assignedAt'] != null ? 'Assigned' : 'Accepted':
          widget.data['assignedAt'] ?? widget.data['acceptedAt'],
      if (widget.data['startedAt'] != null || status == 'in_progress')
        'Started': widget.data['startedAt'],
      if (hasTat) 'Deadline': widget.data['tatDeadline'],
      if (status == 'completed') 'Completed': widget.data['completedAt'],
      if (status == 'approved')
        'Approved': widget.data['approvedAt'] ?? widget.data['reviewedAt'],
      if (status == 'rejected')
        'Rejected': widget.data['rejectedAt'] ?? widget.data['reviewedAt'],
      if (status == 'revoked') 'Revoked': widget.data['revokedAt'],
      if (widget.data['updatedAt'] != null) 'Last updated': widget.data['updatedAt'],
    };

    return Container(
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: isActuallyOverdue && isActive
              ? AppColors.error.withValues(alpha: 0.4)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppColors.border.withValues(alpha: 0.7)),
        ),
        boxShadow: isDark ? null : AppDecorations.shadowMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header: icon · title + client · status ──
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
                child: const Icon(LucideIcons.clipboardList,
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
                            color: isDark ? Colors.white : AppColors.textDark,
                          ),
                    ),
                    if (clientName.isNotEmpty)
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
                                clientName,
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
              const SizedBox(width: AppSizes.sm),
              _buildStatusBadge(status, isDark),
            ],
          ),
          const SizedBox(height: AppSizes.md),

          // ── Timeline ──
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : AppColors.surfaceVariant.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            ),
            child: Column(
              children: [
                for (var i = 0; i < timeline.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : AppColors.border.withValues(alpha: 0.5),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    child: Row(
                      children: [
                        Text(
                          timeline.keys.elementAt(i),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.white54
                                : AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(width: AppSizes.md),
                        Expanded(
                          child: Text(
                            _formatDate(timeline.values.elementAt(i)),
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? Colors.white70
                                  : AppColors.textBody,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── TAT Countdown ─────────────────────────────────
          if (hasTat && isActive) ...[
            const SizedBox(height: AppSizes.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: tatColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                border: Border.all(color: tatColor.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tatColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isActuallyOverdue ? LucideIcons.alertCircle : LucideIcons.timer,
                      size: 17,
                      color: tatColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isActuallyOverdue ? 'DEADLINE PASSED' : 'TAT REMAINING',
                          style: TextStyle(
                            color: tatColor.withValues(alpha: 0.85),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isActuallyOverdue
                              ? 'TAT Overdue!'
                              : _formatDuration(_timeRemaining),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tatColor,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (isActive) ...[
            const SizedBox(height: AppSizes.base),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: isActuallyOverdue ? null : AppDecorations.primaryGradient,
                color: isActuallyOverdue
                    ? (isDark ? Colors.white10 : AppColors.surfaceVariant)
                    : null,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                boxShadow: isActuallyOverdue
                    ? null
                    : AppDecorations.primaryShadow(alpha: 0.18),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                  onTap: isActuallyOverdue || _isPreparing
                      ? null
                      : _prepareAndOpenTask,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_isPreparing) ...[
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          isActuallyOverdue
                              ? 'Time Expired'
                              : (_isPreparing ? 'Preparing task…' : 'Start Working'),
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: isActuallyOverdue
                                ? AppColors.textMuted
                                : Colors.white,
                          ),
                        ),
                        if (!isActuallyOverdue && !_isPreparing) ...[
                          const SizedBox(width: 8),
                          const Icon(LucideIcons.arrowRight,
                              size: 16, color: Colors.white),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ] else if (earningsEnabled) ...[
            // For history view, show payout (hidden when earnings disabled)
            const SizedBox(height: AppSizes.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.success.withValues(alpha: 0.12)
                    : AppColors.successBg,
                borderRadius: BorderRadius.circular(AppSizes.radiusLg),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Payout',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.successLight
                          : AppColors.successDark,
                    ),
                  ),
                  Text(
                    '₹${(widget.data['payout'] ?? 0).toStringAsFixed(0)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: isDark
                          ? AppColors.successLight
                          : AppColors.successDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status, bool isDark) {
    Color color;
    if (status == 'completed' || status == 'approved') {
      color = AppColors.success;
    } else if (status == 'rejected' || status == 'out_of_tat') {
      color = AppColors.error;
    } else {
      color = AppColors.info;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(AppSizes.radiusRound),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              color: isDark ? Colors.white70 : color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}
