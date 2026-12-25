import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../services/job_application_service.dart';

typedef _Json = Map<String, dynamic>;
typedef _JobsSnapshot = QuerySnapshot<_Json>;

const Duration _autoScrollInterval = Duration(seconds: 5);
const Duration _pageAnimation = Duration(milliseconds: 550);
const double _bannerHeight = 310;

Query<_Json> _openJobsQuery() => FirebaseFirestore.instance
    .collection('job_postings')
    .where('status', isEqualTo: 'open');

String _text(_Json data, String key) => (data[key] ?? '').toString();

String _jobTitle(_Json data) => (data['title'] ?? 'Opening').toString();

class SelectedJob {
  const SelectedJob({required this.id, required this.title});

  final String id;
  final String title;
}

/// Shows the rotating job banner if at least one opening exists.
/// Resolves to the job the user chose to apply for, or null if dismissed.
Future<SelectedJob?> showJobBannerPopup(BuildContext context) async {
  try {
    final available = await _openJobsQuery().limit(20).get();
    final hasOpenJob = available.docs.any(
      (doc) => JobApplicationService.isJobOpenForApplication(doc.data()),
    );
    if (!context.mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        !hasOpenJob) {
      return null;
    }
  } catch (error) {
    debugPrint('Unable to check job banner availability: $error');
    return null;
  }

  return showDialog<SelectedJob>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _JobBannerPopup(),
  );
}

class _JobBannerPopup extends StatefulWidget {
  const _JobBannerPopup();

  @override
  State<_JobBannerPopup> createState() => _JobBannerPopupState();
}

class _JobBannerPopupState extends State<_JobBannerPopup> {
  final PageController _pageController = PageController();
  late Stream<_JobsSnapshot> _openings;
  Timer? _autoScrollTimer;
  int _currentPage = 0;
  int _jobCount = 0;
  bool _userInteracting = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _openings = _openJobsQuery().snapshots();
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  // ─── Auto-scroll ──────────────────────────────────────────────────────────

  void _syncAutoScroll(int jobCount) {
    _jobCount = jobCount;
    if (jobCount <= 1 || _userInteracting) {
      _autoScrollTimer?.cancel();
      return;
    }
    if (_autoScrollTimer?.isActive == true) return;

    _autoScrollTimer = Timer.periodic(_autoScrollInterval, (_) {
      if (!mounted || _userInteracting || !_pageController.hasClients) return;
      _pageController.animateToPage(
        (_currentPage + 1) % _jobCount,
        duration: _pageAnimation,
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _pauseAutoScroll() {
    _userInteracting = true;
    _autoScrollTimer?.cancel();
  }

  void _resumeAutoScroll() {
    _userInteracting = false;
    _syncAutoScroll(_jobCount);
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  void _retry() {
    _autoScrollTimer?.cancel();
    _jobCount = 0;
    _currentPage = 0;
    setState(() => _openings = _openJobsQuery().snapshots());
  }

  /// Closes the dialog once, even if the builder runs several times first.
  void _dismissOnce() {
    if (_dismissed) return;
    _dismissed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _select(QueryDocumentSnapshot<_Json> job) => Navigator.of(context).pop(
        SelectedJob(id: job.id, title: _jobTitle(job.data())),
      );

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 520, maxHeight: maxHeight),
        child: StreamBuilder<_JobsSnapshot>(
          stream: _openings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              _syncAutoScroll(0);
              return const _StatusContent(
                icon: LucideIcons.loader,
                title: 'Finding open positions...',
                showProgress: true,
              );
            }
            if (snapshot.hasError) {
              _syncAutoScroll(0);
              return _StatusContent(
                icon: LucideIcons.wifiOff,
                title: 'Unable to load openings',
                message: 'You can continue to login or try again.',
                actionLabel: 'Retry',
                onAction: _retry,
              );
            }

            final jobs = (snapshot.data?.docs ?? const [])
                .where((doc) =>
                    JobApplicationService.isJobOpenForApplication(doc.data()))
                .toList();
            if (jobs.isEmpty) {
              _syncAutoScroll(0);
              _dismissOnce();
              return const SizedBox.shrink();
            }

            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _syncAutoScroll(jobs.length);
            });
            return _buildBanner(jobs);
          },
        ),
      ),
    );
  }

  Widget _buildBanner(List<QueryDocumentSnapshot<_Json>> jobs) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                tooltip: 'Close job openings',
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(LucideIcons.x, color: colors.onSurfaceVariant),
              ),
            ),
          ),
          Flexible(
            child: Listener(
              onPointerDown: (_) => _pauseAutoScroll(),
              onPointerUp: (_) => _resumeAutoScroll(),
              onPointerCancel: (_) => _resumeAutoScroll(),
              child: SizedBox(
                height: _bannerHeight,
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: jobs.length,
                  onPageChanged: (page) => setState(() => _currentPage = page),
                  itemBuilder: (context, index) => _JobBannerCard(
                    data: jobs[index].data(),
                    onApply: () => _select(jobs[index]),
                  ),
                ),
              ),
            ),
          ),
          if (jobs.length > 1) ...[
            const SizedBox(height: 12),
            _PageDots(count: jobs.length, current: _currentPage),
          ],
        ],
      ),
    );
  }
}

// ─── Presentational widgets ───────────────────────────────────────────────────

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (index) {
          final selected = index == current;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: selected ? 20 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: selected ? colors.primary : colors.outlineVariant,
              borderRadius: BorderRadius.circular(99),
            ),
          );
        }),
      ),
    );
  }
}

class _JobBannerCard extends StatelessWidget {
  const _JobBannerCard({required this.data, required this.onApply});

  final _Json data;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final location = _text(data, 'location');
    final payNote = _text(data, 'payNote');
    final description = _text(data, 'description');

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _jobTitle(data),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          if (location.isNotEmpty || payNote.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (location.isNotEmpty)
                  _JobMeta(icon: LucideIcons.mapPin, text: location),
                if (payNote.isNotEmpty)
                  _JobMeta(icon: LucideIcons.wallet, text: payNote),
              ],
            ),
          ],
          if (description.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              description,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onApply,
              icon: const Icon(LucideIcons.arrowUpRight, size: 18),
              label: const Text('Apply now'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                backgroundColor: theme.brightness == Brightness.light
                    ? AppColors.primaryDark
                    : colors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _JobMeta extends StatelessWidget {
  const _JobMeta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colors.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusContent extends StatelessWidget {
  const _StatusContent({
    required this.icon,
    required this.title,
    this.message,
    this.showProgress = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? message;
  final bool showProgress;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 42),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showProgress)
            const SizedBox(
              width: 30,
              height: 30,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          else
            Icon(icon, size: 34, color: colors.primary),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (message != null) ...[
            const SizedBox(height: 7),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: onAction,
              icon: const Icon(LucideIcons.refreshCw, size: 17),
              label: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}