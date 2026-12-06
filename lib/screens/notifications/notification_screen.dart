import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../core/theme/app_decorations.dart';
import '../../models/notification_model.dart';
import '../../services/notification_service.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../routes.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({Key? key}) : super(key: key);

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) return '${difference.inMinutes} mins ago';
    if (difference.inHours < 24) return '${difference.inHours} hours ago';
    if (difference.inDays == 1) return 'Yesterday';
    return '${difference.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Notifications'),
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
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSizes.md),
            child: TextButton.icon(
              onPressed: () async {
                await NotificationService().markAllAsRead();
                if (!context.mounted) return;
                SnackBarUtils.showSuccess(
                  'All notifications marked as read.',
                );
              },
              icon: const Icon(LucideIcons.checkCheck, size: 16),
              label: const Text('Read all'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.12),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.md,
                  vertical: AppSizes.sm,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSizes.radiusRound),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: NotificationService().getUserNotifications(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const _NotificationLoadingState();
          }
          if (snapshot.hasError) {
            return _NotificationMessageState(
              icon: LucideIcons.alertCircle,
              title: 'Unable to load notifications',
              message: 'Please check your connection and try again.',
              isDark: isDark,
              isError: true,
            );
          }

          final notifications = snapshot.data ?? [];

          if (notifications.isEmpty) {
            return _NotificationMessageState(
              icon: LucideIcons.bellOff,
              title: 'You’re all caught up',
              message: 'Important task and account updates will appear here.',
              isDark: isDark,
            );
          }

          return ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPaddingH,
              AppSizes.xl,
              AppSizes.screenPaddingH,
              AppSizes.xxxl,
            ),
            itemCount: notifications.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return _NotificationOverview(
                  total: notifications.length,
                  unread: notifications.where((item) => !item.read).length,
                  isDark: isDark,
                );
              }
              final notification = notifications[index - 1];
              return NotificationTile(
                notification: notification,
                timeText: _formatTime(notification.createdAt),
              );
            },
          );
        },
      ),
    );
  }
}

class _NotificationOverview extends StatelessWidget {
  const _NotificationOverview({
    required this.total,
    required this.unread,
    required this.isDark,
  });

  final int total;
  final int unread;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.lg),
      padding: const EdgeInsets.all(AppSizes.lg),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [
                  AppColors.primary.withValues(alpha: 0.22),
                  AppColors.primaryDark.withValues(alpha: 0.08),
                ]
              : [AppColors.primary.withValues(alpha: 0.12), AppColors.infoBg],
        ),
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.28 : 0.16),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(AppSizes.radiusLg),
            ),
            child: const Icon(
              LucideIcons.inbox,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSizes.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$total ${total == 1 ? 'notification' : 'notifications'}',
                  style: TextStyle(
                    color: isDark ? Colors.white : AppColors.textDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  unread == 0
                      ? 'Everything has been read'
                      : '$unread ${unread == 1 ? 'update needs' : 'updates need'} your attention',
                  style: TextStyle(
                    color: isDark ? Colors.white60 : AppColors.textMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          if (unread > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppSizes.radiusRound),
              ),
              child: Text(
                '$unread new',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationLoadingState extends StatelessWidget {
  const _NotificationLoadingState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
    );
  }
}

class _NotificationMessageState extends StatelessWidget {
  const _NotificationMessageState({
    required this.icon,
    required this.title,
    required this.message,
    required this.isDark,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool isDark;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? AppColors.error : AppColors.primary;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSizes.screenPaddingH),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(AppSizes.xxl),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(AppSizes.radiusXxl),
            border: Border.all(
              color: color.withValues(alpha: isDark ? 0.24 : 0.14),
            ),
            boxShadow: isDark ? null : AppDecorations.shadowMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 30, color: color),
              ),
              const SizedBox(height: AppSizes.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.white : AppColors.textDark,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: AppSizes.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isDark ? Colors.white54 : AppColors.textMuted,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A reusable widget to display a single notification item.
class NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final String timeText;

  const NotificationTile({
    Key? key,
    required this.notification,
    required this.timeText,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSizes.radiusXl),
        boxShadow: isDark ? null : AppDecorations.shadowSm,
      ),
      child: Material(
        color: notification.read
            ? Theme.of(context).cardColor
            : (isDark
                ? AppColors.primary.withValues(alpha: 0.12)
                : AppColors.infoBg.withValues(alpha: 0.52)),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusXl),
          side: BorderSide(
            color: notification.read
                ? Theme.of(context).dividerColor.withValues(alpha: 0.7)
                : AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.18),
          ),
        ),
        child: InkWell(
          onTap: () async {
            if (!notification.read) {
              await NotificationService().markAsRead(notification.id);
            }

            final String? relatedTaskId = notification.relatedTaskId;
            final String? relatedSubmissionId =
                notification.relatedSubmissionId;

            if (!context.mounted) return;
            if (relatedSubmissionId != null && relatedSubmissionId.isNotEmpty) {
              Navigator.pushNamed(
                context,
                AppRoutes.submissionDetail,
                arguments: {'submissionId': relatedSubmissionId},
              );
            } else if (relatedTaskId != null && relatedTaskId.isNotEmpty) {
              Navigator.pushNamed(
                context,
                AppRoutes.taskList,
                arguments: {'taskId': relatedTaskId},
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.lg,
              vertical: AppSizes.lg,
            ),
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Icon Box ──
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getIconBackgroundColor(isDark),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _getIconData(),
                  color: _getIconColor(isDark),
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSizes.md),

              // ── Content ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              color: isDark ? Colors.white : AppColors.textDark,
                              fontSize: 15,
                              fontWeight: notification.read
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                            ),
                          ),
                        ),
                        if (!notification.read)
                          Container(
                            margin: const EdgeInsets.only(
                                left: AppSizes.sm, top: 4),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.info,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: TextStyle(
                        color: notification.read
                            ? (isDark ? Colors.white60 : AppColors.textBody)
                            : (isDark ? Colors.white : AppColors.textDark),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: AppSizes.sm),
                    Text(
                      timeText,
                      style: TextStyle(
                        color: isDark ? Colors.white38 : AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getIconData() {
    switch (notification.type) {
      case 'task_assigned':
      case 'task_submission_received':
        return LucideIcons.briefcase;
      case 'payment_released':
      case 'withdrawal_approved':
        return LucideIcons.banknote;
      case 'submission_approved':
        return LucideIcons.checkCircle;
      case 'submission_rejected':
      case 'withdrawal_rejected':
        return LucideIcons.xCircle;
      case 'admin_message':
      default:
        return LucideIcons.bell;
    }
  }

  Color _getIconColor(bool isDark) {
    switch (notification.type) {
      case 'task_assigned':
      case 'task_submission_received':
        return isDark ? AppColors.primaryLight : AppColors.primary;
      case 'payment_released':
      case 'withdrawal_approved':
      case 'submission_approved':
        return isDark ? AppColors.successLight : AppColors.success;
      case 'submission_rejected':
      case 'withdrawal_rejected':
        return isDark ? AppColors.errorLight : AppColors.error;
      case 'admin_message':
      default:
        return isDark ? AppColors.infoLight : AppColors.info;
    }
  }

  Color _getIconBackgroundColor(bool isDark) {
    switch (notification.type) {
      case 'task_assigned':
      case 'task_submission_received':
        return isDark 
          ? AppColors.primary.withValues(alpha: 0.15) 
          : AppColors.primaryLight.withValues(alpha: 0.1);
      case 'payment_released':
      case 'withdrawal_approved':
      case 'submission_approved':
        return isDark 
          ? AppColors.success.withValues(alpha: 0.15) 
          : AppColors.successBg;
      case 'submission_rejected':
      case 'withdrawal_rejected':
        return isDark 
          ? AppColors.error.withValues(alpha: 0.15) 
          : AppColors.errorBg;
      case 'admin_message':
      default:
        return isDark 
          ? AppColors.info.withValues(alpha: 0.15) 
          : AppColors.infoBg;
    }
  }
}
