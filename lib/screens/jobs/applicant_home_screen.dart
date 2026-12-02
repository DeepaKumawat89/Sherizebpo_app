import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../routes.dart';

typedef _Json = Map<String, dynamic>;
typedef _JsonSnapshot = QuerySnapshot<_Json>;

const Map<String, String> _statusLabels = {
  'interviewing': 'Interviewing',
  'hired': 'Hired',
  'rejected': 'Not selected',
};
const String _defaultStatusLabel = 'Under review';

String _text(_Json data, String key) => (data[key] ?? '').toString();

/// Home for applicants (users.onboardingStatus == 'applicant'): browse open
/// jobs and apply. Once hired, they log in with issued credentials.
class ApplicantHomeScreen extends StatefulWidget {
  const ApplicantHomeScreen({super.key});

  @override
  State<ApplicantHomeScreen> createState() => _ApplicantHomeScreenState();
}

class _ApplicantHomeScreenState extends State<ApplicantHomeScreen> {
  final _db = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  final Set<String> _applying = {};

  late final Stream<_JsonSnapshot> _applications;
  late final Stream<_JsonSnapshot> _openings;

  String _name = '';
  String _email = '';
  String _phone = '';

  @override
  void initState() {
    super.initState();
    _applications = _db
        .collection('job_applications')
        .where('applicantUid', isEqualTo: _auth.currentUser?.uid ?? '')
        .snapshots();
    _openings = _db
        .collection('job_postings')
        .where('status', isEqualTo: 'open')
        .snapshots();
    _loadProfile();
  }

  // ─── Actions ──────────────────────────────────────────────────────────────

  Future<void> _loadProfile() async {
    final user = _auth.currentUser;
    if (user == null) return;
    _phone = user.phoneNumber ?? '';
    try {
      final snap = await _db.collection('users').doc(user.uid).get();
      final data = snap.data() ?? {};
      if (!mounted) return;
      setState(() {
        _name = (data['fullName'] ?? data['name'] ?? '').toString();
        _email = (data['email'] ?? user.email ?? '').toString();
        _phone = (data['phone'] ?? user.phoneNumber ?? '').toString();
      });
    } catch (_) {
      // Profile is optional; the application is still submitted without it.
    }
  }

  Future<void> _apply(String jobId, String jobTitle) async {
    final user = _auth.currentUser;
    if (user == null || _applying.contains(jobId)) return;
    setState(() => _applying.add(jobId));
    try {
      await _db.collection('job_applications').add({
        'jobId': jobId,
        'jobTitle': jobTitle,
        'applicantUid': user.uid,
        'applicantName': _name,
        'applicantPhone': _phone,
        'applicantEmail': _email,
        'status': 'applied',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        SnackBarUtils.showSuccess(
          'Applied to "$jobTitle". We\'ll review your application.',
        );
      }
    } catch (e) {
      if (mounted) SnackBarUtils.showError('Could not apply: $e');
    } finally {
      if (mounted) setState(() => _applying.remove(jobId));
    }
  }

  Future<void> _logout() async {
    await _auth.signOut();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  /// Maps jobId → application status for this applicant.
  static Map<String, String> _statusByJob(_JsonSnapshot? snapshot) => {
        for (final doc in snapshot?.docs ?? const <QueryDocumentSnapshot<_Json>>[])
          _text(doc.data(), 'jobId'):
              (doc.data()['status'] ?? 'applied').toString(),
      };

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Job Openings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.background,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(LucideIcons.logOut, size: 20),
            onPressed: _logout,
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<_JsonSnapshot>(
          stream: _applications,
          builder: (context, appSnap) {
            final appliedStatus = _statusByJob(appSnap.data);

            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(AppSizes.screenPaddingH),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      _WelcomeCard(
                        name: _name,
                        hasApplied: appliedStatus.isNotEmpty,
                      ),
                      const SizedBox(height: AppSizes.lg),
                      Text(
                        'Open Positions',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSizes.sm),
                    ]),
                  ),
                ),
                _buildJobs(appliedStatus),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildJobs(Map<String, String> appliedStatus) {
    return StreamBuilder<_JsonSnapshot>(
      stream: _openings,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) return const _EmptyJobs();

        return SliverPadding(
          padding:
              const EdgeInsets.symmetric(horizontal: AppSizes.screenPaddingH),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final doc = docs[i];
                final title = _text(doc.data(), 'title');
                return _JobCard(
                  data: doc.data(),
                  appliedState: appliedStatus[doc.id],
                  applying: _applying.contains(doc.id),
                  onApply: () => _apply(
                    doc.id,
                    title.isEmpty ? 'Opening' : title,
                  ),
                );
              },
              childCount: docs.length,
            ),
          ),
        );
      },
    );
  }
}

// ─── Presentational widgets ───────────────────────────────────────────────────

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.name, required this.hasApplied});

  final String name;
  final bool hasApplied;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final firstName = name.isNotEmpty ? ', ${name.split(' ').first}' : '';

    return Container(
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        color: isDark
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            hasApplied ? LucideIcons.clock : LucideIcons.briefcase,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: AppSizes.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasApplied ? 'Application under review' : 'Welcome$firstName!',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  hasApplied
                      ? 'Our team will review your application and contact you for an interview. Once hired, you\'ll receive login details to start tasks.'
                      : 'Apply to an opening below to get started. After a short interview, we\'ll issue your login and unlock tasks.',
                  style: const TextStyle(
                    color: AppColors.textMuted,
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
}

class _EmptyJobs extends StatelessWidget {
  const _EmptyJobs();

  @override
  Widget build(BuildContext context) {
    return const SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.all(40),
        child: Column(
          children: [
            Icon(LucideIcons.briefcase, size: 40, color: AppColors.textLight),
            SizedBox(height: 12),
            Text(
              'No openings right now. Please check back soon.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.data,
    required this.appliedState,
    required this.applying,
    required this.onApply,
  });

  final _Json data;
  final String? appliedState;
  final bool applying;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final title = data['title'] == null ? 'Opening' : _text(data, 'title');
    final location = _text(data, 'location');
    final payNote = _text(data, 'payNote');
    final description = _text(data, 'description');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.md),
      padding: const EdgeInsets.all(AppSizes.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppSizes.radiusLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              if (location.isNotEmpty)
                _Meta(icon: LucideIcons.mapPin, text: location),
              if (payNote.isNotEmpty)
                _Meta(icon: LucideIcons.wallet, text: payNote),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              description,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 13,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: appliedState != null
                ? _AppliedBadge(status: appliedState!)
                : _ApplyButton(applying: applying, onPressed: onApply),
          ),
        ],
      ),
    );
  }
}

class _AppliedBadge extends StatelessWidget {
  const _AppliedBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
      ),
      child: Text(
        'Applied · ${_statusLabels[status] ?? _defaultStatusLabel}',
        style: const TextStyle(
          color: AppColors.success,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ApplyButton extends StatelessWidget {
  const _ApplyButton({required this.applying, required this.onPressed});

  final bool applying;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: applying ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        ),
      ),
      child: applying
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Text('Apply', style: TextStyle(fontWeight: FontWeight.w700)),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.textMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
        ),
      ],
    );
  }
}