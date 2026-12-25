// import 'dart:async';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:cloud_functions/cloud_functions.dart';
// import 'package:file_picker/file_picker.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'package:flutter/foundation.dart' show kIsWeb;
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:lucide_icons/lucide_icons.dart';

// import '../../core/constants/constants.dart';
// import '../../core/utils/snackbar_utils.dart';
// import '../../services/job_application_service.dart';

// typedef _JobsSnapshot = QuerySnapshot<Map<String, dynamic>>;

// const double _maxContentWidth = 840;
// const double _cardRadius = 16;
// const double _controlRadius = 12;

// /// Primary call-to-action colour, shared by the list and the apply sheet.
// Color _ctaColor(ThemeData theme) => theme.brightness == Brightness.light
//     ? AppColors.primaryDark
//     : theme.colorScheme.primary;

// String _text(Map<String, dynamic> data, String key, [String fallback = '']) =>
//     (data[key] ?? fallback).toString();

// String? _currentUidIfInitialized() {
//   if (Firebase.apps.isEmpty) return null;
//   return FirebaseAuth.instance.currentUser?.uid;
// }

// // ─── Public jobs screen ───────────────────────────────────────────────────────

// /// Landing screen: anyone can browse open positions and apply.
// class PublicJobsScreen extends StatefulWidget {
//   const PublicJobsScreen({super.key, this.firestore});

//   final FirebaseFirestore? firestore;

//   @override
//   State<PublicJobsScreen> createState() => _PublicJobsScreenState();
// }

// class _PublicJobsScreenState extends State<PublicJobsScreen> {
//   late Stream<_JobsSnapshot> _openings;

//   @override
//   void initState() {
//     super.initState();
//     _openings = _watchOpenings();
//   }

//   Stream<_JobsSnapshot> _watchOpenings() =>
//       (widget.firestore ?? FirebaseFirestore.instance)
//           .collection('job_postings')
//           .where('status', isEqualTo: 'open')
//           .snapshots();

//   void _retry() => setState(() => _openings = _watchOpenings());

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;

//     return Scaffold(
//       backgroundColor: theme.scaffoldBackgroundColor,
//       appBar: AppBar(
//         backgroundColor: colors.surface,
//         surfaceTintColor: Colors.transparent,
//         elevation: 0,
//         scrolledUnderElevation: 0,
//         title: Text(
//           'Job Portal',
//           style: theme.textTheme.titleLarge?.copyWith(
//             fontWeight: FontWeight.w700,
//           ),
//         ),
//         bottom: PreferredSize(
//           preferredSize: const Size.fromHeight(1),
//           child: Divider(height: 1, color: colors.outlineVariant),
//         ),
//       ),
//       body: SafeArea(
//         top: false,
//         child: Center(
//           child: ConstrainedBox(
//             constraints: const BoxConstraints(maxWidth: _maxContentWidth),
//             child: StreamBuilder<_JobsSnapshot>(
//               stream: _openings,
//               builder: (context, snapshot) {
//                 final waiting =
//                     snapshot.connectionState == ConnectionState.waiting;
//                 final hasError = snapshot.hasError;
//                 final docs = (snapshot.data?.docs ?? const [])
//                     .where((doc) =>
//                         JobApplicationService.isJobOpenForApplication(
//                             doc.data()))
//                     .toList();
//                 final showJobs = !waiting && !hasError && docs.isNotEmpty;

//                 final subtitle = waiting || hasError
//                     ? 'Careers at Sherize'
//                     : '${docs.length} ${docs.length == 1 ? 'role' : 'roles'} available';

//                 return ListView.builder(
//                   padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
//                   itemCount: showJobs ? docs.length + 1 : 2,
//                   itemBuilder: (context, index) {
//                     if (index == 0) return _Header(subtitle: subtitle);
//                     if (showJobs) {
//                       final doc = docs[index - 1];
//                       return _JobCard(jobId: doc.id, data: doc.data());
//                     }
//                     return _StatusCard(
//                       state: waiting
//                           ? _LoadState.loading
//                           : hasError
//                               ? _LoadState.error
//                               : _LoadState.empty,
//                       onRetry: _retry,
//                     );
//                   },
//                 );
//               },
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _Header extends StatelessWidget {
//   const _Header({required this.subtitle});

//   final String subtitle;

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);

//     return Padding(
//       padding: const EdgeInsets.only(bottom: 20),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(
//             'Open positions',
//             style: theme.textTheme.headlineSmall?.copyWith(
//               fontWeight: FontWeight.w800,
//               letterSpacing: 0,
//             ),
//           ),
//           const SizedBox(height: 6),
//           Text(
//             subtitle,
//             style: theme.textTheme.bodyMedium?.copyWith(
//               color: theme.colorScheme.onSurfaceVariant,
//               letterSpacing: 0,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ─── Loading / error / empty ──────────────────────────────────────────────────

// enum _LoadState { loading, error, empty }

// class _StatusCard extends StatelessWidget {
//   const _StatusCard({required this.state, required this.onRetry});

//   final _LoadState state;
//   final VoidCallback onRetry;

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;
//     final isLoading = state == _LoadState.loading;
//     final isError = state == _LoadState.error;

//     return Container(
//       margin: const EdgeInsets.only(top: 8),
//       padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
//       decoration: _cardDecoration(colors),
//       child: Column(
//         children: [
//           if (isLoading)
//             const SizedBox(
//               width: 28,
//               height: 28,
//               child: CircularProgressIndicator(strokeWidth: 2),
//             )
//           else
//             _IconTile(
//               icon: isError ? LucideIcons.wifiOff : LucideIcons.briefcase,
//               size: 64,
//               iconSize: 28,
//               circle: true,
//             ),
//           const SizedBox(height: 20),
//           Text(
//             isLoading
//                 ? 'Loading openings...'
//                 : isError
//                     ? 'Unable to load openings'
//                     : 'No open positions right now',
//             textAlign: TextAlign.center,
//             style: theme.textTheme.titleMedium?.copyWith(
//               fontWeight: FontWeight.w700,
//               letterSpacing: 0,
//             ),
//           ),
//           if (!isLoading) ...[
//             const SizedBox(height: 8),
//             Text(
//               isError
//                   ? 'Check your connection and try again.'
//                   : 'Please check back for new opportunities.',
//               textAlign: TextAlign.center,
//               style: theme.textTheme.bodyMedium?.copyWith(
//                 color: colors.onSurfaceVariant,
//                 height: 1.4,
//                 letterSpacing: 0,
//               ),
//             ),
//           ],
//           if (isError) ...[
//             const SizedBox(height: 12),
//             TextButton.icon(
//               onPressed: onRetry,
//               icon: const Icon(LucideIcons.refreshCw, size: 18),
//               label: const Text('Retry'),
//             ),
//           ],
//         ],
//       ),
//     );
//   }
// }

// // ─── Job card ─────────────────────────────────────────────────────────────────

// BoxDecoration _cardDecoration(ColorScheme colors) => BoxDecoration(
//       color: colors.surface,
//       borderRadius: BorderRadius.circular(_cardRadius),
//       border: Border.all(color: colors.outlineVariant),
//     );

// class _IconTile extends StatelessWidget {
//   const _IconTile({
//     required this.icon,
//     this.size = 48,
//     this.iconSize = 22,
//     this.circle = false,
//   });

//   final IconData icon;
//   final double size;
//   final double iconSize;
//   final bool circle;

//   @override
//   Widget build(BuildContext context) {
//     final colors = Theme.of(context).colorScheme;

//     return Container(
//       width: size,
//       height: size,
//       decoration: BoxDecoration(
//         color: colors.primaryContainer,
//         shape: circle ? BoxShape.circle : BoxShape.rectangle,
//         borderRadius: circle ? null : BorderRadius.circular(_controlRadius),
//       ),
//       child: Icon(icon, size: iconSize, color: colors.onPrimaryContainer),
//     );
//   }
// }

// class _JobCard extends StatelessWidget {
//   const _JobCard({required this.jobId, required this.data});

//   final String jobId;
//   final Map<String, dynamic> data;

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;
//     final title = _text(data, 'title', 'Opening');
//     final location = _text(data, 'location');
//     final payNote = _text(data, 'payNote');
//     final description = _text(data, 'description');

//     return Container(
//       margin: const EdgeInsets.only(bottom: AppSizes.md),
//       padding: const EdgeInsets.all(AppSizes.md + 4),
//       decoration: _cardDecoration(colors),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               const _IconTile(icon: LucideIcons.briefcase),
//               const SizedBox(width: 14),
//               Expanded(
//                 child: Text(
//                   title,
//                   style: theme.textTheme.titleMedium?.copyWith(
//                     fontWeight: FontWeight.w700,
//                     height: 1.3,
//                     letterSpacing: 0,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           if (location.isNotEmpty || payNote.isNotEmpty) ...[
//             const SizedBox(height: 16),
//             Wrap(
//               spacing: 8,
//               runSpacing: 8,
//               children: [
//                 if (location.isNotEmpty)
//                   _MetaChip(icon: LucideIcons.mapPin, text: location),
//                 if (payNote.isNotEmpty)
//                   _MetaChip(icon: LucideIcons.wallet, text: payNote),
//               ],
//             ),
//           ],
//           if (description.isNotEmpty) ...[
//             const SizedBox(height: 16),
//             Text(
//               description,
//               style: theme.textTheme.bodyMedium?.copyWith(
//                 color: colors.onSurfaceVariant,
//                 height: 1.55,
//                 letterSpacing: 0,
//               ),
//             ),
//           ],
//           const SizedBox(height: 18),
//           Divider(height: 1, color: colors.outlineVariant),
//           const SizedBox(height: 14),
//           SizedBox(
//             width: double.infinity,
//             child: FilledButton.icon(
//               onPressed: () => showPublicJobApplicationSheet(
//                 context,
//                 jobId: jobId,
//                 jobTitle: title,
//               ),
//               icon: const Icon(LucideIcons.arrowUpRight, size: 18),
//               label: const Text('Apply now'),
//               style: FilledButton.styleFrom(
//                 minimumSize: const Size(0, 48),
//                 backgroundColor: _ctaColor(theme),
//                 foregroundColor: colors.onPrimary,
//                 textStyle: const TextStyle(
//                   fontSize: 14,
//                   fontWeight: FontWeight.w600,
//                   letterSpacing: 0,
//                 ),
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(_controlRadius),
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _MetaChip extends StatelessWidget {
//   const _MetaChip({required this.icon, required this.text});

//   final IconData icon;
//   final String text;

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;

//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
//       decoration: BoxDecoration(
//         color: colors.surfaceContainerHighest.withValues(alpha: 0.4),
//         borderRadius: BorderRadius.circular(999),
//         border: Border.all(color: colors.outlineVariant),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Icon(icon, size: 16, color: colors.onSurfaceVariant),
//           const SizedBox(width: 8),
//           Flexible(
//             child: Text(
//               text,
//               style: theme.textTheme.bodyMedium?.copyWith(
//                 color: colors.onSurface,
//                 fontWeight: FontWeight.w500,
//                 height: 1.3,
//                 letterSpacing: 0,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ─── Application sheet ────────────────────────────────────────────────────────

// Future<bool?> showPublicJobApplicationSheet(
//   BuildContext context, {
//   required String jobId,
//   required String jobTitle,
//   String? initialName,
//   String? initialPhone,
//   String? initialEmail,
// }) {
//   return showModalBottomSheet<bool>(
//     context: context,
//     isScrollControlled: true,
//     useSafeArea: true,
//     constraints: const BoxConstraints(maxWidth: 600),
//     backgroundColor: Theme.of(context).colorScheme.surface,
//     shape: const RoundedRectangleBorder(
//       borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
//     ),
//     builder: (_) => _ApplySheet(
//       jobId: jobId,
//       jobTitle: jobTitle,
//       initialName: initialName,
//       initialPhone: initialPhone,
//       initialEmail: initialEmail,
//     ),
//   );
// }

// enum _SubmitPhase { idle, uploading, submitting }

// class _ApplySheet extends StatefulWidget {
//   const _ApplySheet({
//     required this.jobId,
//     required this.jobTitle,
//     this.initialName,
//     this.initialPhone,
//     this.initialEmail,
//   });

//   final String jobId;
//   final String jobTitle;
//   final String? initialName;
//   final String? initialPhone;
//   final String? initialEmail;

//   @override
//   State<_ApplySheet> createState() => _ApplySheetState();
// }

// class _ApplySheetState extends State<_ApplySheet> {
//   final _formKey = GlobalKey<FormState>();
//   late final TextEditingController _name;
//   late final TextEditingController _phone;
//   late final TextEditingController _email;

//   PlatformFile? _resumeFile;
//   String? _resumeError;
//   String? _submitError;
//   double _uploadProgress = 0;
//   _SubmitPhase _phase = _SubmitPhase.idle;

//   ResumeUploadSession? _uploadSession;
//   UploadedResumeRef? _uploadedResume;
//   UploadTask? _activeUploadTask;
//   bool _applicationSaved = false;

//   JobApplicationSubmissionResult? _pendingEmailOutcome;
//   String? _submittedEmail;
//   bool _retryingEmail = false;

//   bool get _submitting => _phase != _SubmitPhase.idle;

//   @override
//   void initState() {
//     super.initState();
//     _name = TextEditingController(text: (widget.initialName ?? '').trim());
//     _phone = TextEditingController(
//       text: JobApplicationService.normalizeIndianPhone(
//         widget.initialPhone ?? '',
//       ),
//     );
//     _email = TextEditingController(text: (widget.initialEmail ?? '').trim());
//   }

//   @override
//   void dispose() {
//     if (_activeUploadTask != null) {
//       unawaited(_activeUploadTask!.cancel().catchError((_) => false));
//     }
//     if (_uploadedResume != null && !_applicationSaved) {
//       unawaited(
//         JobApplicationService.cleanupPendingUpload(
//           upload: _uploadedResume!,
//           uid: _currentUidIfInitialized(),
//         ),
//       );
//     }
//     _name.dispose();
//     _phone.dispose();
//     _email.dispose();
//     super.dispose();
//   }

//   Future<void> _pickResume() async {
//     if (_submitting) return;
//     try {
//       final result = await FilePicker.platform.pickFiles(
//         type: FileType.custom,
//         allowedExtensions: JobApplicationService.allowedResumeExtensions,
//         withData: kIsWeb,
//       );
//       if (!mounted || result == null || result.files.isEmpty) return;

//       final picked = result.files.first;
//       final error = JobApplicationService.validateResumeFile(picked);

//       if (_uploadedResume != null) {
//         final stale = _uploadedResume!;
//         _uploadedResume = null;
//         _uploadSession = null;
//         unawaited(
//           JobApplicationService.cleanupPendingUpload(
//             upload: stale,
//             uid: _currentUidIfInitialized(),
//           ),
//         );
//       }

//       setState(() {
//         _submitError = null;
//         _uploadProgress = 0;
//         if (error != null) {
//           _resumeFile = null;
//           _resumeError = error;
//         } else {
//           _resumeFile = picked;
//           _resumeError = null;
//         }
//       });
//     } catch (_) {
//       if (!mounted) return;
//       setState(() {
//         _resumeError = 'Could not open file picker. Please try again.';
//       });
//     }
//   }

//   void _clearResume() {
//     if (_submitting) return;
//     if (_uploadedResume != null) {
//       final stale = _uploadedResume!;
//       _uploadedResume = null;
//       _uploadSession = null;
//       unawaited(
//         JobApplicationService.cleanupPendingUpload(
//           upload: stale,
//           uid: _currentUidIfInitialized(),
//         ),
//       );
//     }
//     setState(() {
//       _resumeFile = null;
//       _resumeError = null;
//       _uploadProgress = 0;
//     });
//   }

//   Future<void> _submit() async {
//     if (_submitting) return;
//     final formValid = _formKey.currentState?.validate() ?? false;
//     final resumeValidation =
//         JobApplicationService.validateResumeFile(_resumeFile);

//     if (!formValid || resumeValidation != null) {
//       setState(() {
//         _resumeError = resumeValidation;
//         _submitError = null;
//       });
//       return;
//     }

//     FocusScope.of(context).unfocus();
//     setState(() {
//       _resumeError = null;
//       _submitError = null;
//     });

//     final uid = _currentUidIfInitialized();
//     final email = _email.text.trim().toLowerCase();

//     try {
//       var uploaded = _uploadedResume;
//       if (uploaded == null) {
//         setState(() {
//           _phase = _SubmitPhase.uploading;
//           _uploadProgress = 0;
//         });

//         _uploadSession ??= JobApplicationService.createUploadSession();
//         uploaded = await JobApplicationService.uploadResumeFile(
//           file: _resumeFile!,
//           jobId: widget.jobId,
//           session: _uploadSession!,
//           uid: uid,
//           onProgress: (value) {
//             if (mounted) setState(() => _uploadProgress = value);
//           },
//           onTaskReady: (task) => _activeUploadTask = task,
//         );
//         _uploadedResume = uploaded;
//         _activeUploadTask = null;
//       }

//       if (!mounted) return;
//       setState(() => _phase = _SubmitPhase.submitting);

//       final result = await JobApplicationService.submitApplication(
//         jobId: widget.jobId,
//         jobTitle: widget.jobTitle,
//         name: _name.text.trim(),
//         phone: _phone.text.trim(),
//         email: email,
//         uploadedResume: uploaded,
//       );

//       _applicationSaved = true;
//       _uploadedResume = null;
//       _uploadSession = null;

//       if (!mounted) return;
//       if (result.emailSent) {
//         Navigator.pop(context, true);
//         SnackBarUtils.showSuccess(
//           'Application and resume received! A confirmation email was sent to $email.',
//         );
//         return;
//       }

//       setState(() {
//         _phase = _SubmitPhase.idle;
//         _pendingEmailOutcome = result;
//         _submittedEmail = email;
//       });
//     } on FirebaseFunctionsException catch (e) {
//       if (_uploadedResume != null &&
//           !JobApplicationService.isTransientSubmissionError(e)) {
//         final stale = _uploadedResume!;
//         _uploadedResume = null;
//         _uploadSession = null;
//         await JobApplicationService.cleanupPendingUpload(
//           upload: stale,
//           uid: uid,
//         );
//       }
//       if (mounted) {
//         setState(() {
//           _submitError = e.message ?? 'Could not apply. Try again.';
//         });
//       }
//     } on FirebaseException catch (e) {
//       if (mounted) {
//         setState(() {
//           _submitError = e.message ?? 'Resume upload failed. Please try again.';
//         });
//       }
//     } catch (_) {
//       if (mounted) {
//         setState(() {
//           _submitError = 'Could not submit your application. Try again.';
//         });
//       }
//     } finally {
//       _activeUploadTask = null;
//       if (mounted && _phase != _SubmitPhase.idle) {
//         setState(() => _phase = _SubmitPhase.idle);
//       }
//     }
//   }

//   Future<void> _retryConfirmationEmail() async {
//     final outcome = _pendingEmailOutcome;
//     if (outcome == null || _retryingEmail) return;
//     final retryToken = outcome.retryToken ?? '';
//     if (retryToken.isEmpty && _currentUidIfInitialized() == null) return;

//     setState(() => _retryingEmail = true);
//     try {
//       final result = await JobApplicationService.retryConfirmationEmail(
//         applicationId: outcome.id,
//         retryToken: retryToken,
//       );
//       if (!mounted) return;
//       if (result.emailSent) {
//         Navigator.pop(context, true);
//         SnackBarUtils.showSuccess(
//           'Application received and confirmation email sent to ${_submittedEmail ?? 'your email'}.',
//         );
//         return;
//       }
//       setState(() {
//         _pendingEmailOutcome = JobApplicationSubmissionResult(
//           id: outcome.id,
//           success: true,
//           emailStatus: result.emailStatus,
//           emailError: result.emailError ??
//               'Still unable to send confirmation email. Please try again.',
//           retryToken: result.retryToken ?? outcome.retryToken,
//         );
//       });
//     } on FirebaseFunctionsException catch (e) {
//       if (mounted) {
//         SnackBarUtils.showError(
//           e.message ?? 'Could not resend confirmation email.',
//         );
//       }
//     } catch (_) {
//       if (mounted) {
//         SnackBarUtils.showError('Could not resend confirmation email.');
//       }
//     } finally {
//       if (mounted) setState(() => _retryingEmail = false);
//     }
//   }

//   static String? _validateName(String? v) =>
//       (v == null || v.trim().length < 2) ? 'Enter your name' : null;

//   static String? _validatePhone(String? v) =>
//       (v == null || !JobApplicationService.isValidIndianPhone(v))
//           ? 'Enter a valid 10-digit number'
//           : null;

//   static String? _validateEmail(String? v) =>
//       (v == null || !JobApplicationService.isValidEmail(v))
//           ? 'Enter a valid email address'
//           : null;

//   InputDecoration _decoration(ColorScheme colors, String label, IconData icon) {
//     OutlineInputBorder border(Color color, [double width = 1]) =>
//         OutlineInputBorder(
//           borderRadius: BorderRadius.circular(_controlRadius),
//           borderSide: BorderSide(color: color, width: width),
//         );

//     return InputDecoration(
//       labelText: label,
//       prefixIcon: Icon(icon, size: 20),
//       counterText: '',
//       filled: true,
//       fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.3),
//       border: border(colors.outlineVariant),
//       enabledBorder: border(colors.outlineVariant),
//       focusedBorder: border(colors.primary, 1.5),
//       errorBorder: border(colors.error),
//       focusedErrorBorder: border(colors.error, 1.5),
//     );
//   }

//   Widget _buildEmailRetryView(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;
//     final outcome = _pendingEmailOutcome!;

//     return Column(
//       mainAxisSize: MainAxisSize.min,
//       crossAxisAlignment: CrossAxisAlignment.stretch,
//       children: [
//         Center(
//           child: Container(
//             width: 40,
//             height: 4,
//             decoration: BoxDecoration(
//               color: AppColors.border,
//               borderRadius: BorderRadius.circular(2),
//             ),
//           ),
//         ),
//         const SizedBox(height: 20),
//         Row(
//           children: [
//             Container(
//               width: 44,
//               height: 44,
//               decoration: BoxDecoration(
//                 color: AppColors.success.withValues(alpha: 0.14),
//                 borderRadius: BorderRadius.circular(_controlRadius),
//               ),
//               child: const Icon(
//                 LucideIcons.checkCircle2,
//                 color: AppColors.success,
//                 size: 22,
//               ),
//             ),
//             const SizedBox(width: 12),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     'Application received',
//                     style: theme.textTheme.titleMedium?.copyWith(
//                       fontWeight: FontWeight.w700,
//                     ),
//                   ),
//                   const SizedBox(height: 2),
//                   Text(
//                     widget.jobTitle,
//                     maxLines: 2,
//                     overflow: TextOverflow.ellipsis,
//                     style: theme.textTheme.bodySmall?.copyWith(
//                       color: colors.onSurfaceVariant,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 18),
//         Container(
//           padding: const EdgeInsets.all(14),
//           decoration: BoxDecoration(
//             color: colors.tertiaryContainer.withValues(alpha: 0.35),
//             borderRadius: BorderRadius.circular(_controlRadius),
//             border: Border.all(color: colors.outlineVariant),
//           ),
//           child: Row(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Icon(LucideIcons.mailWarning, size: 18, color: colors.onSurface),
//               const SizedBox(width: 10),
//               Expanded(
//                 child: Text(
//                   '${outcome.emailError ?? 'Your application was saved, but confirmation email delivery failed.'} (${_submittedEmail ?? ''})',
//                   style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
//                 ),
//               ),
//             ],
//           ),
//         ),
//         const SizedBox(height: 20),
//         ElevatedButton.icon(
//           onPressed: _retryingEmail ? null : _retryConfirmationEmail,
//           icon: _retryingEmail
//               ? const SizedBox(
//                   width: 18,
//                   height: 18,
//                   child: CircularProgressIndicator(
//                     strokeWidth: 2,
//                     color: Colors.white,
//                   ),
//                 )
//               : const Icon(LucideIcons.refreshCw, size: 18),
//           label: Text(
//             _retryingEmail ? 'Sending email...' : 'Retry confirmation email',
//             style: const TextStyle(fontWeight: FontWeight.w700),
//           ),
//           style: ElevatedButton.styleFrom(
//             minimumSize: const Size(0, 50),
//             elevation: 0,
//             backgroundColor: _ctaColor(theme),
//             foregroundColor: colors.onPrimary,
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(_controlRadius),
//             ),
//           ),
//         ),
//         const SizedBox(height: 10),
//         OutlinedButton(
//           onPressed:
//               _retryingEmail ? null : () => Navigator.pop(context, true),
//           style: OutlinedButton.styleFrom(
//             minimumSize: const Size(0, 48),
//             shape: RoundedRectangleBorder(
//               borderRadius: BorderRadius.circular(_controlRadius),
//             ),
//           ),
//           child: const Text('Done'),
//         ),
//         const SizedBox(height: 8),
//       ],
//     );
//   }

//   Widget _buildResumePicker(ThemeData theme, ColorScheme colors) {
//     final hasFile = _resumeFile != null;
//     final hasError = _resumeError != null;
//     final borderColor = hasError
//         ? colors.error
//         : hasFile
//             ? AppColors.success
//             : colors.outlineVariant;

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.stretch,
//       children: [
//         Text(
//           'Upload resume *',
//           style: theme.textTheme.labelLarge?.copyWith(
//             fontWeight: FontWeight.w700,
//           ),
//         ),
//         const SizedBox(height: 4),
//         Text(
//           'PDF, DOC, or DOCX up to 5 MB',
//           style: theme.textTheme.bodySmall?.copyWith(
//             color: colors.onSurfaceVariant,
//           ),
//         ),
//         const SizedBox(height: 10),
//         Container(
//           padding: const EdgeInsets.all(14),
//           decoration: BoxDecoration(
//             color: colors.surfaceContainerHighest.withValues(alpha: 0.28),
//             borderRadius: BorderRadius.circular(_controlRadius),
//             border: Border.all(color: borderColor),
//           ),
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               if (hasFile)
//                 Row(
//                   children: [
//                     Icon(LucideIcons.fileText, size: 20, color: colors.primary),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: Column(
//                         crossAxisAlignment: CrossAxisAlignment.start,
//                         children: [
//                           Text(
//                             _resumeFile!.name,
//                             maxLines: 1,
//                             overflow: TextOverflow.ellipsis,
//                             style: theme.textTheme.bodyMedium?.copyWith(
//                               fontWeight: FontWeight.w600,
//                             ),
//                           ),
//                           Text(
//                             JobApplicationService.formatFileSize(
//                               _resumeFile!.size,
//                             ),
//                             style: theme.textTheme.bodySmall?.copyWith(
//                               color: colors.onSurfaceVariant,
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                     if (!_submitting)
//                       IconButton(
//                         tooltip: 'Remove resume',
//                         onPressed: _clearResume,
//                         icon: const Icon(LucideIcons.x, size: 18),
//                       ),
//                   ],
//                 )
//               else
//                 Row(
//                   children: [
//                     Icon(
//                       LucideIcons.upload,
//                       size: 18,
//                       color: colors.onSurfaceVariant,
//                     ),
//                     const SizedBox(width: 10),
//                     Expanded(
//                       child: Text(
//                         'No file selected',
//                         style: theme.textTheme.bodyMedium?.copyWith(
//                           color: colors.onSurfaceVariant,
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               const SizedBox(height: 10),
//               OutlinedButton.icon(
//                 onPressed: _submitting ? null : _pickResume,
//                 icon: const Icon(LucideIcons.upload, size: 17),
//                 label: Text(hasFile ? 'Change resume' : 'Upload resume'),
//                 style: OutlinedButton.styleFrom(
//                   minimumSize: const Size(0, 44),
//                   shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(_controlRadius),
//                   ),
//                 ),
//               ),
//               if (_submitting) ...[
//                 const SizedBox(height: 12),
//                 Row(
//                   mainAxisAlignment: MainAxisAlignment.spaceBetween,
//                   children: [
//                     Text(
//                       _phase == _SubmitPhase.uploading
//                           ? 'Uploading resume...'
//                           : 'Submitting application...',
//                       style: theme.textTheme.bodySmall?.copyWith(
//                         fontWeight: FontWeight.w600,
//                       ),
//                     ),
//                     Text(
//                       _phase == _SubmitPhase.uploading
//                           ? '${(_uploadProgress * 100).round()}%'
//                           : 'Saving',
//                       style: theme.textTheme.bodySmall?.copyWith(
//                         color: colors.onSurfaceVariant,
//                       ),
//                     ),
//                   ],
//                 ),
//                 const SizedBox(height: 6),
//                 LinearProgressIndicator(
//                   value: _phase == _SubmitPhase.uploading
//                       ? _uploadProgress
//                       : null,
//                   minHeight: 6,
//                   borderRadius: BorderRadius.circular(99),
//                 ),
//               ],
//             ],
//           ),
//         ),
//         if (hasError) ...[
//           const SizedBox(height: 6),
//           Text(
//             _resumeError!,
//             style: theme.textTheme.bodySmall?.copyWith(
//               color: colors.error,
//               fontWeight: FontWeight.w500,
//             ),
//           ),
//         ],
//       ],
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final colors = theme.colorScheme;
//     final uploadPercent = (_uploadProgress * 100).round();

//     return PopScope(
//       canPop: !_submitting,
//       child: Padding(
//         padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
//         child: SafeArea(
//           top: false,
//           child: SingleChildScrollView(
//             padding: const EdgeInsets.fromLTRB(
//               AppSizes.lg,
//               AppSizes.md,
//               AppSizes.lg,
//               AppSizes.lg,
//             ),
//             child: _pendingEmailOutcome != null
//                 ? _buildEmailRetryView(context)
//                 : Form(
//                     key: _formKey,
//                     child: Column(
//                       mainAxisSize: MainAxisSize.min,
//                       crossAxisAlignment: CrossAxisAlignment.stretch,
//                       children: [
//                         Center(
//                           child: Container(
//                             width: 40,
//                             height: 4,
//                             decoration: BoxDecoration(
//                               color: AppColors.border,
//                               borderRadius: BorderRadius.circular(2),
//                             ),
//                           ),
//                         ),
//                         const SizedBox(height: 20),
//                         Row(
//                           children: [
//                             const _IconTile(
//                               icon: LucideIcons.send,
//                               size: 44,
//                               iconSize: 20,
//                             ),
//                             const SizedBox(width: 12),
//                             Expanded(
//                               child: Column(
//                                 crossAxisAlignment: CrossAxisAlignment.start,
//                                 children: [
//                                   Text(
//                                     'Apply',
//                                     style: theme.textTheme.bodySmall?.copyWith(
//                                       color: colors.onSurfaceVariant,
//                                       letterSpacing: 0,
//                                     ),
//                                   ),
//                                   const SizedBox(height: 2),
//                                   Text(
//                                     widget.jobTitle,
//                                     maxLines: 2,
//                                     overflow: TextOverflow.ellipsis,
//                                     style: const TextStyle(
//                                       fontSize: 17,
//                                       fontWeight: FontWeight.w700,
//                                       height: 1.3,
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ),
//                           ],
//                         ),
//                         const SizedBox(height: 20),
//                         Divider(height: 1, color: colors.outlineVariant),
//                         if (_submitError != null) ...[
//                           const SizedBox(height: 16),
//                           Container(
//                             padding: const EdgeInsets.all(12),
//                             decoration: BoxDecoration(
//                               color: colors.errorContainer,
//                               borderRadius:
//                                   BorderRadius.circular(_controlRadius),
//                             ),
//                             child: Row(
//                               crossAxisAlignment: CrossAxisAlignment.start,
//                               children: [
//                                 Icon(
//                                   LucideIcons.alertCircle,
//                                   size: 18,
//                                   color: colors.onErrorContainer,
//                                 ),
//                                 const SizedBox(width: 8),
//                                 Expanded(
//                                   child: Text(
//                                     _submitError!,
//                                     style: theme.textTheme.bodySmall?.copyWith(
//                                       color: colors.onErrorContainer,
//                                       fontWeight: FontWeight.w500,
//                                     ),
//                                   ),
//                                 ),
//                               ],
//                             ),
//                           ),
//                         ],
//                         const SizedBox(height: 20),
//                         TextFormField(
//                           controller: _name,
//                           enabled: !_submitting,
//                           textCapitalization: TextCapitalization.words,
//                           textInputAction: TextInputAction.next,
//                           autofillHints: const [AutofillHints.name],
//                           decoration: _decoration(
//                               colors, 'Full name *', LucideIcons.user),
//                           validator: _validateName,
//                         ),
//                         const SizedBox(height: 14),
//                         TextFormField(
//                           controller: _phone,
//                           enabled: !_submitting,
//                           keyboardType: TextInputType.phone,
//                           textInputAction: TextInputAction.next,
//                           autofillHints: const [
//                             AutofillHints.telephoneNumberNational
//                           ],
//                           maxLength: 10,
//                           inputFormatters: [
//                             FilteringTextInputFormatter.digitsOnly
//                           ],
//                           decoration: _decoration(
//                             colors,
//                             '10-digit mobile number *',
//                             LucideIcons.phone,
//                           ),
//                           validator: _validatePhone,
//                         ),
//                         const SizedBox(height: 14),
//                         TextFormField(
//                           controller: _email,
//                           enabled: !_submitting,
//                           keyboardType: TextInputType.emailAddress,
//                           textInputAction: TextInputAction.done,
//                           autofillHints: const [AutofillHints.email],
//                           decoration: _decoration(
//                             colors,
//                             'Email address *',
//                             LucideIcons.mail,
//                           ),
//                           validator: _validateEmail,
//                         ),
//                         const SizedBox(height: 16),
//                         _buildResumePicker(theme, colors),
//                         const SizedBox(height: 24),
//                         ElevatedButton(
//                           onPressed: _submitting ? null : _submit,
//                           style: ElevatedButton.styleFrom(
//                             minimumSize: const Size(0, 52),
//                             elevation: 0,
//                             backgroundColor: _ctaColor(theme),
//                             foregroundColor: colors.onPrimary,
//                             shape: RoundedRectangleBorder(
//                               borderRadius:
//                                   BorderRadius.circular(_controlRadius),
//                             ),
//                           ),
//                           child: _submitting
//                               ? Row(
//                                   mainAxisAlignment: MainAxisAlignment.center,
//                                   children: [
//                                     const SizedBox(
//                                       width: 18,
//                                       height: 18,
//                                       child: CircularProgressIndicator(
//                                         strokeWidth: 2,
//                                         color: Colors.white,
//                                       ),
//                                     ),
//                                     const SizedBox(width: 10),
//                                     Text(
//                                       _phase == _SubmitPhase.uploading
//                                           ? 'Uploading ($uploadPercent%)...'
//                                           : 'Submitting...',
//                                       style: const TextStyle(
//                                         fontSize: 15,
//                                         fontWeight: FontWeight.w700,
//                                       ),
//                                     ),
//                                   ],
//                                 )
//                               : const Text(
//                                   'Submit Application',
//                                   style: TextStyle(
//                                     fontSize: 15,
//                                     fontWeight: FontWeight.w700,
//                                   ),
//                                 ),
//                         ),
//                         const SizedBox(height: 8),
//                       ],
//                     ),
//                   ),
//           ),
//         ),
//       ),
//     );
//   }
// }

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/constants.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../services/job_application_service.dart';

typedef _JobsSnapshot = QuerySnapshot<Map<String, dynamic>>;

const double _maxContentWidth = 840;
const double _cardRadius = 16;
const double _controlRadius = 12;
const double _compactWidth = 360;

/// Primary call-to-action colour, shared by the list and the apply sheet.
Color _ctaColor(ThemeData theme) => theme.brightness == Brightness.light
    ? AppColors.primaryDark
    : theme.colorScheme.primary;

RoundedRectangleBorder _controlShape() => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_controlRadius),
    );

String _text(Map<String, dynamic> data, String key, [String fallback = '']) =>
    (data[key] ?? fallback).toString();

String? _currentUidIfInitialized() {
  if (Firebase.apps.isEmpty) return null;
  return FirebaseAuth.instance.currentUser?.uid;
}

/// Keeps 10 digits, dropping a pasted or autofilled +91 / 0 prefix.
class _IndianMobileFormatter extends TextInputFormatter {
  static final _nonDigits = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(_nonDigits, '');
    final pasted = newValue.text.length - oldValue.text.length > 1;
    if (pasted && digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (pasted && digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 10) return oldValue;
    if (digits == newValue.text) return newValue;
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}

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
    final compact = MediaQuery.sizeOf(context).width < _compactWidth;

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
                final docs = (snapshot.data?.docs ?? const [])
                    .where((doc) =>
                        JobApplicationService.isJobOpenForApplication(
                            doc.data()))
                    .toList();
                final showJobs = !waiting && !hasError && docs.isNotEmpty;

                final subtitle = waiting || hasError
                    ? 'Careers at Sherize'
                    : '${docs.length} ${docs.length == 1 ? 'role' : 'roles'} available';

                return ListView.builder(
                  padding: compact
                      ? const EdgeInsets.fromLTRB(16, 20, 16, 24)
                      : const EdgeInsets.fromLTRB(20, 28, 20, 32),
                  itemCount: showJobs ? docs.length + 1 : 2,
                  itemBuilder: (context, index) {
                    if (index == 0) return _Header(subtitle: subtitle);
                    if (showJobs) {
                      final doc = docs[index - 1];
                      return _JobCard(
                        key: ValueKey(doc.id),
                        jobId: doc.id,
                        data: doc.data(),
                      );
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
  const _JobCard({super.key, required this.jobId, required this.data});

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
    final compact = MediaQuery.sizeOf(context).width < _compactWidth;

    return Container(
      margin: const EdgeInsets.only(bottom: AppSizes.md),
      padding: EdgeInsets.all(compact ? AppSizes.md : AppSizes.md + 4),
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
                shape: _controlShape(),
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

Future<bool?> showPublicJobApplicationSheet(
  BuildContext context, {
  required String jobId,
  required String jobTitle,
  String? initialName,
  String? initialPhone,
  String? initialEmail,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // A drag bypasses PopScope and could interrupt a submission.
    enableDrag: false,
    constraints: const BoxConstraints(maxWidth: 600),
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _ApplySheet(
      jobId: jobId,
      jobTitle: jobTitle,
      initialName: initialName,
      initialPhone: initialPhone,
      initialEmail: initialEmail,
    ),
  );
}

enum _SubmitPhase { idle, uploading, submitting }

class _ApplySheet extends StatefulWidget {
  const _ApplySheet({
    required this.jobId,
    required this.jobTitle,
    this.initialName,
    this.initialPhone,
    this.initialEmail,
  });

  final String jobId;
  final String jobTitle;
  final String? initialName;
  final String? initialPhone;
  final String? initialEmail;

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;

  PlatformFile? _resumeFile;
  String? _resumeError;
  String? _submitError;
  double _uploadProgress = 0;
  _SubmitPhase _phase = _SubmitPhase.idle;

  ResumeUploadSession? _uploadSession;
  UploadedResumeRef? _uploadedResume;
  UploadTask? _activeUploadTask;
  bool _applicationSaved = false;

  JobApplicationSubmissionResult? _pendingEmailOutcome;
  String? _submittedEmail;
  bool _retryingEmail = false;

  bool get _submitting => _phase != _SubmitPhase.idle;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: (widget.initialName ?? '').trim());
    _phone = TextEditingController(
      text: JobApplicationService.normalizeIndianPhone(
        widget.initialPhone ?? '',
      ),
    );
    _email = TextEditingController(text: (widget.initialEmail ?? '').trim());
  }

  @override
  void dispose() {
    if (_activeUploadTask != null) {
      unawaited(_activeUploadTask!.cancel().catchError((_) => false));
    }
    if (!_applicationSaved) _discardUpload();
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  /// Deletes an uploaded resume that is no longer needed.
  void _discardUpload() {
    final stale = _uploadedResume;
    if (stale == null) return;
    _uploadedResume = null;
    _uploadSession = null;
    unawaited(
      JobApplicationService.cleanupPendingUpload(
        upload: stale,
        uid: _currentUidIfInitialized(),
      ),
    );
  }

  Future<void> _pickResume() async {
    if (_submitting) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: JobApplicationService.allowedResumeExtensions,
        withData: kIsWeb,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final picked = result.files.first;
      final error = JobApplicationService.validateResumeFile(picked);
      _discardUpload();

      setState(() {
        _submitError = null;
        _uploadProgress = 0;
        _resumeFile = error == null ? picked : null;
        _resumeError = error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _resumeError = 'Could not open file picker. Please try again.';
      });
    }
  }

  void _clearResume() {
    if (_submitting) return;
    _discardUpload();
    setState(() {
      _resumeFile = null;
      _resumeError = null;
      _uploadProgress = 0;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final formValid = _formKey.currentState?.validate() ?? false;
    final resumeValidation =
        JobApplicationService.validateResumeFile(_resumeFile);

    if (!formValid || resumeValidation != null) {
      setState(() {
        _resumeError = resumeValidation;
        _submitError = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _resumeError = null;
      _submitError = null;
    });

    final uid = _currentUidIfInitialized();
    final email = _email.text.trim().toLowerCase();

    try {
      var uploaded = _uploadedResume;
      if (uploaded == null) {
        setState(() {
          _phase = _SubmitPhase.uploading;
          _uploadProgress = 0;
        });

        _uploadSession ??= JobApplicationService.createUploadSession();
        uploaded = await JobApplicationService.uploadResumeFile(
          file: _resumeFile!,
          jobId: widget.jobId,
          session: _uploadSession!,
          uid: uid,
          onProgress: (value) {
            if (mounted) setState(() => _uploadProgress = value);
          },
          onTaskReady: (task) => _activeUploadTask = task,
        );
        _uploadedResume = uploaded;
        _activeUploadTask = null;
      }

      if (!mounted) return;
      setState(() => _phase = _SubmitPhase.submitting);

      final result = await JobApplicationService.submitApplication(
        jobId: widget.jobId,
        jobTitle: widget.jobTitle,
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        email: email,
        uploadedResume: uploaded,
      );

      _applicationSaved = true;
      _uploadedResume = null;
      _uploadSession = null;

      if (!mounted) return;
      if (result.emailSent) {
        Navigator.pop(context, true);
        SnackBarUtils.showSuccess(
          'Application and resume received! A confirmation email was sent to $email.',
        );
        return;
      }

      setState(() {
        _phase = _SubmitPhase.idle;
        _pendingEmailOutcome = result;
        _submittedEmail = email;
      });
    } on FirebaseFunctionsException catch (e) {
      if (_uploadedResume != null &&
          !JobApplicationService.isTransientSubmissionError(e)) {
        final stale = _uploadedResume!;
        _uploadedResume = null;
        _uploadSession = null;
        await JobApplicationService.cleanupPendingUpload(
          upload: stale,
          uid: uid,
        );
      }
      _showSubmitError(e.message ?? 'Could not apply. Try again.');
    } on FirebaseException catch (e) {
      _showSubmitError(e.message ?? 'Resume upload failed. Please try again.');
    } catch (_) {
      _showSubmitError('Could not submit your application. Try again.');
    } finally {
      _activeUploadTask = null;
      if (mounted && _phase != _SubmitPhase.idle) {
        setState(() => _phase = _SubmitPhase.idle);
      }
    }
  }

  void _showSubmitError(String message) {
    if (mounted) setState(() => _submitError = message);
  }

  Future<void> _retryConfirmationEmail() async {
    final outcome = _pendingEmailOutcome;
    if (outcome == null || _retryingEmail) return;
    final retryToken = outcome.retryToken ?? '';
    if (retryToken.isEmpty && _currentUidIfInitialized() == null) return;

    setState(() => _retryingEmail = true);
    try {
      final result = await JobApplicationService.retryConfirmationEmail(
        applicationId: outcome.id,
        retryToken: retryToken,
      );
      if (!mounted) return;
      if (result.emailSent) {
        Navigator.pop(context, true);
        SnackBarUtils.showSuccess(
          'Application received and confirmation email sent to ${_submittedEmail ?? 'your email'}.',
        );
        return;
      }
      setState(() {
        _pendingEmailOutcome = JobApplicationSubmissionResult(
          id: outcome.id,
          success: true,
          emailStatus: result.emailStatus,
          emailError: result.emailError ??
              'Still unable to send confirmation email. Please try again.',
          retryToken: result.retryToken ?? outcome.retryToken,
        );
      });
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        SnackBarUtils.showError(
          e.message ?? 'Could not resend confirmation email.',
        );
      }
    } catch (_) {
      if (mounted) {
        SnackBarUtils.showError('Could not resend confirmation email.');
      }
    } finally {
      if (mounted) setState(() => _retryingEmail = false);
    }
  }

  static String? _validateName(String? v) {
    final name = v?.trim() ?? '';
    if (name.length < 2) return 'Enter your name';
    final allowed = RegExp(r"^[\p{L}\p{M} .'’-]+$", unicode: true);
    final hasLetter = RegExp(r'\p{L}', unicode: true);
    if (!allowed.hasMatch(name) || !hasLetter.hasMatch(name)) {
      return 'Use letters only';
    }
    return null;
  }

  static String? _validatePhone(String? v) =>
      (v == null || !JobApplicationService.isValidIndianPhone(v))
          ? 'Enter a valid 10-digit number'
          : null;

  static String? _validateEmail(String? v) =>
      (v == null || !JobApplicationService.isValidEmail(v.trim()))
          ? 'Enter a valid email address'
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
      errorMaxLines: 2,
      filled: true,
      fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.3),
      border: border(colors.outlineVariant),
      enabledBorder: border(colors.outlineVariant),
      disabledBorder: border(colors.outlineVariant),
      focusedBorder: border(colors.primary, 1.5),
      errorBorder: border(colors.error),
      focusedErrorBorder: border(colors.error, 1.5),
    );
  }

  ButtonStyle _primaryButtonStyle(ThemeData theme) => ElevatedButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        elevation: 0,
        backgroundColor: _ctaColor(theme),
        foregroundColor: theme.colorScheme.onPrimary,
        disabledBackgroundColor: _ctaColor(theme).withValues(alpha: 0.7),
        disabledForegroundColor: theme.colorScheme.onPrimary,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        shape: _controlShape(),
      );

  Widget _spinner(Color color) => SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );

  Widget _buildEmailRetryView(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final outcome = _pendingEmailOutcome!;
    final canRetry = (outcome.retryToken ?? '').isNotEmpty ||
        _currentUidIfInitialized() != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.success.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(_controlRadius),
              ),
              child: const Icon(
                LucideIcons.checkCircle2,
                color: AppColors.success,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Application received',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.jobTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.tertiaryContainer.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(_controlRadius),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.mailWarning, size: 18, color: colors.onSurface),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${outcome.emailError ?? 'Your application was saved, but confirmation email delivery failed.'} (${_submittedEmail ?? ''})',
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (canRetry) ...[
          ElevatedButton.icon(
            onPressed: _retryingEmail ? null : _retryConfirmationEmail,
            icon: _retryingEmail
                ? _spinner(colors.onPrimary)
                : const Icon(LucideIcons.refreshCw, size: 18),
            label: Text(
              _retryingEmail ? 'Sending email...' : 'Retry confirmation email',
              textAlign: TextAlign.center,
            ),
            style: _primaryButtonStyle(theme),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton(
          onPressed: _retryingEmail ? null : () => Navigator.pop(context, true),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            shape: _controlShape(),
          ),
          child: const Text('Done'),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildResumePicker(ThemeData theme, ColorScheme colors) {
    final file = _resumeFile;
    final error = _resumeError;
    final borderColor = error != null
        ? colors.error
        : file != null
            ? AppColors.success
            : colors.outlineVariant;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Upload resume *',
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text('PDF, DOC, or DOCX up to 5 MB', style: muted),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(_controlRadius),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    file != null ? LucideIcons.fileText : LucideIcons.upload,
                    size: 20,
                    color:
                        file != null ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: file == null
                        ? Text('No file selected', style: muted)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                file.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                JobApplicationService.formatFileSize(file.size),
                                style: muted,
                              ),
                            ],
                          ),
                  ),
                  if (file != null && !_submitting)
                    IconButton(
                      tooltip: 'Remove resume',
                      onPressed: _clearResume,
                      icon: const Icon(LucideIcons.x, size: 18),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickResume,
                icon: const Icon(LucideIcons.upload, size: 17),
                label: Text(file != null ? 'Change resume' : 'Upload resume'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  shape: _controlShape(),
                ),
              ),
              if (_submitting) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _phase == _SubmitPhase.uploading
                            ? 'Uploading resume...'
                            : 'Submitting application...',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _phase == _SubmitPhase.uploading
                          ? '${(_uploadProgress * 100).round()}%'
                          : 'Saving',
                      style: muted,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value:
                      _phase == _SubmitPhase.uploading ? _uploadProgress : null,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(99),
                ),
              ],
            ],
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSheetHeader(ThemeData theme, ColorScheme colors) {
    return Row(
      children: [
        const _IconTile(icon: LucideIcons.send, size: 44, iconSize: 20),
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
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Close',
          onPressed: _submitting ? null : () => Navigator.maybePop(context),
          icon: const Icon(LucideIcons.x, size: 20),
        ),
      ],
    );
  }

  Widget _buildSubmitError(ThemeData theme, ColorScheme colors) {
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.errorContainer,
          borderRadius: BorderRadius.circular(_controlRadius),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              LucideIcons.alertCircle,
              size: 18,
              color: colors.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _submitError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onErrorContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(ThemeData theme, ColorScheme colors) {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSheetHeader(theme, colors),
            const SizedBox(height: 16),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              enabled: !_submitting,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              inputFormatters: [LengthLimitingTextInputFormatter(60)],
              decoration: _decoration(colors, 'Full name *', LucideIcons.user),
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
              inputFormatters: [_IndianMobileFormatter()],
              decoration: _decoration(
                colors,
                '10-digit mobile number *',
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
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [
                FilteringTextInputFormatter.deny(RegExp(r'\s')),
              ],
              decoration:
                  _decoration(colors, 'Email address *', LucideIcons.mail),
              validator: _validateEmail,
              onFieldSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            _buildResumePicker(theme, colors),
            if (_submitError != null) ...[
              const SizedBox(height: 16),
              _buildSubmitError(theme, colors),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _submitting ? null : _submit,
              style: _primaryButtonStyle(theme),
              child: _submitting
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _spinner(colors.onPrimary),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            _phase == _SubmitPhase.uploading
                                ? 'Uploading (${(_uploadProgress * 100).round()}%)...'
                                : 'Submitting...',
                          ),
                        ),
                      ],
                    )
                  : const Text('Submit Application'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact = MediaQuery.sizeOf(context).width < _compactWidth;
    final side = compact ? AppSizes.md : AppSizes.lg;

    return PopScope(
      canPop: !_submitting,
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(side, AppSizes.md, side, AppSizes.lg),
            child: _pendingEmailOutcome != null
                ? _buildEmailRetryView(context)
                : _buildForm(theme, colors),
          ),
        ),
      ),
    );
  }
}
