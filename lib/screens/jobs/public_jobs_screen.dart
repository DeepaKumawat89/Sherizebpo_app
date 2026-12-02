
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../core/utils/snackbar_utils.dart';

typedef _JobsSnapshot = QuerySnapshot<Map<String, dynamic>>;

const double _maxContentWidth = 840;
const double _cardRadius = 16;
const double _controlRadius = 12;
final RegExp _phonePattern = RegExp(r'^[6-9]\d{9}$');

/// Primary call-to-action colour, shared by the list and the apply sheet.
Color _ctaColor(ThemeData theme) => theme.brightness == Brightness.light
    ? AppColors.primaryDark
    : theme.colorScheme.primary;

String _text(Map<String, dynamic> data, String key, [String fallback = '']) =>
    (data[key] ?? fallback).toString();

// ─── Public jobs screen ───────────────────────────────────────────────────────

/// Landing screen: anyone can browse open positions and apply.
class PublicJobsScreen extends StatefulWidget {
  const PublicJobsScreen({super.key, this.firestore});

  final FirebaseFirestore? firestore;

  @override
  State<PublicJobsScreen> createState() => _PublicJobsScreenState();
}

class _PublicJobsScreenState extends State<PublicJobsScreen> {
  late Stream<_JobsSnapshot> _openings;

  @override
  void initState() {
    super.initState();
    _openings = _watchOpenings();
  }

  Stream<_JobsSnapshot> _watchOpenings() =>
      (widget.firestore ?? FirebaseFirestore.instance)
          .collection('job_postings')
          .where('status', isEqualTo: 'open')
          .snapshots();

  void _retry() => setState(() => _openings = _watchOpenings());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Job Portal',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: colors.outlineVariant),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: StreamBuilder<_JobsSnapshot>(
              stream: _openings,
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                final hasError = snapshot.hasError;
                final docs = snapshot.data?.docs ?? const [];
                final showJobs = !waiting && !hasError && docs.isNotEmpty;

                final subtitle = waiting || hasError
                    ? 'Careers at Sherize'
                    : '${docs.length} ${docs.length == 1 ? 'role' : 'roles'} available';

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
                  itemCount: showJobs ? docs.length + 1 : 2,
                  itemBuilder: (context, index) {
                    if (index == 0) return _Header(subtitle: subtitle);
                    if (showJobs) {
                      final doc = docs[index - 1];
                      return _JobCard(jobId: doc.id, data: doc.data());
                    }
                    return _StatusCard(
                      state: waiting
                          ? _LoadState.loading
                          : hasError
                              ? _LoadState.error
                              : _LoadState.empty,
                      onRetry: _retry,
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.subtitle});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Open positions',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Loading / error / empty ──────────────────────────────────────────────────

enum _LoadState { loading, error, empty }

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.onRetry});

  final _LoadState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isLoading = state == _LoadState.loading;
    final isError = state == _LoadState.error;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      decoration: _cardDecoration(colors),
      child: Column(
        children: [
          if (isLoading)
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            _IconTile(
              icon: isError ? LucideIcons.wifiOff : LucideIcons.briefcase,
              size: 64,
              iconSize: 28,
              circle: true,
            ),
          const SizedBox(height: 20),
          Text(
            isLoading
                ? 'Loading openings...'
                : isError
                    ? 'Unable to load openings'
                    : 'No open positions right now',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0,
            ),
          ),
          if (!isLoading) ...[
            const SizedBox(height: 8),
            Text(
              isError
                  ? 'Check your connection and try again.'
                  : 'Please check back for new opportunities.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
                letterSpacing: 0,
              ),
            ),
          ],
          if (isError) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

// ─── Job card ─────────────────────────────────────────────────────────────────

BoxDecoration _cardDecoration(ColorScheme colors) => BoxDecoration(
      color: colors.surface,
      borderRadius: BorderRadius.circular(_cardRadius),
      border: Border.all(color: colors.outlineVariant),
    );

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    this.size = 48,
    this.iconSize = 22,
    this.circle = false,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(_controlRadius),
      ),
      child: Icon(icon, size: iconSize, color: colors.onPrimaryContainer),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.jobId, required this.data});

  final String jobId;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = _text(data, 'title', 'Opening');
    final location = _text(data, 'location');
    final payNote = _text(data, 'payNote');
    final description = _text(data, 'description');

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.md),
      padding: const EdgeInsets.all(AppSizes.md + 4),
      decoration: _cardDecoration(colors),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconTile(icon: LucideIcons.briefcase),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ],
          ),
          if (location.isNotEmpty || payNote.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (location.isNotEmpty)
                  _MetaChip(icon: LucideIcons.mapPin, text: location),
                if (payNote.isNotEmpty)
                  _MetaChip(icon: LucideIcons.wallet, text: payNote),
              ],
            ),
          ],
          if (description.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.55,
                letterSpacing: 0,
              ),
            ),
          ],
          const SizedBox(height: 18),
          Divider(height: 1, color: colors.outlineVariant),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => showPublicJobApplicationSheet(
                context,
                jobId: jobId,
                jobTitle: title,
              ),
              icon: const Icon(LucideIcons.arrowUpRight, size: 18),
              label: const Text('Apply now'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                backgroundColor: _ctaColor(theme),
                foregroundColor: colors.onPrimary,
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(_controlRadius),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: colors.onSurfaceVariant),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
                height: 1.3,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Application sheet ────────────────────────────────────────────────────────

Future<void> showPublicJobApplicationSheet(
  BuildContext context, {
  required String jobId,
  required String jobTitle,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ApplySheet(jobId: jobId, jobTitle: jobTitle),
  );
}

class _ApplySheet extends StatefulWidget {
  const _ApplySheet({required this.jobId, required this.jobTitle});

  final String jobId;
  final String jobTitle;

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      await FirebaseFunctions.instance
          .httpsCallable('submitPublicApplication')
          .call({
        'jobId': widget.jobId,
        'jobTitle': widget.jobTitle,
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
      });
      if (!mounted) return;
      Navigator.pop(context);
      SnackBarUtils.showSuccess(
        'Application submitted! Our team will contact you for an interview.',
      );
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        SnackBarUtils.showError(e.message ?? 'Could not apply. Try again.');
      }
    } catch (_) {
      if (mounted) SnackBarUtils.showError('Could not apply. Try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static String? _validateName(String? v) =>
      (v == null || v.trim().length < 2) ? 'Enter your name' : null;

  static String? _validatePhone(String? v) =>
      (v == null || !_phonePattern.hasMatch(v.trim()))
          ? 'Enter a valid 10-digit number'
          : null;

  static String? _validateEmail(String? v) =>
      (v != null && v.trim().isNotEmpty && !v.contains('@'))
          ? 'Enter a valid email'
          : null;

  InputDecoration _decoration(ColorScheme colors, String label, IconData icon) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(_controlRadius),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      counterText: '',
      filled: true,
      fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.3),
      border: border(colors.outlineVariant),
      enabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, 1.5),
      errorBorder: border(colors.error),
      focusedErrorBorder: border(colors.error, 1.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.lg,
            AppSizes.md,
            AppSizes.lg,
            AppSizes.lg,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const _IconTile(
                      icon: LucideIcons.send,
                      size: 44,
                      iconSize: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Apply',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              letterSpacing: 0,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.jobTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Divider(height: 1, color: colors.outlineVariant),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _name,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: _decoration(colors, 'Full name', LucideIcons.user),
                  validator: _validateName,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _phone,
                  enabled: !_submitting,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  maxLength: 10,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: _decoration(
                    colors,
                    '10-digit mobile number',
                    LucideIcons.phone,
                  ),
                  validator: _validatePhone,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _email,
                  enabled: !_submitting,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.email],
                  decoration: _decoration(
                    colors,
                    'Email (optional)',
                    LucideIcons.mail,
                  ),
                  validator: _validateEmail,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    elevation: 0,
                    backgroundColor: _ctaColor(theme),
                    foregroundColor: colors.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(_controlRadius),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Submit Application',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}