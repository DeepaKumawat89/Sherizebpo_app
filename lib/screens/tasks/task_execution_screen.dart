import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/constants.dart';
import '../../core/utils/call_lifecycle.dart';
import '../../core/utils/snackbar_utils.dart';
import '../../core/utils/string_utils.dart';
import '../../routes.dart';
import '../../services/task_service.dart';

/// Screen palette: indigo + white + black only.
class _Pal {
  static const indigo = Color(0xFF4F46E5);
  static const indigoDeep = Color(0xFF3730A3);
  static const indigoLight = Color(0xFFA5B4FC);
  static const indigoTint = Color(0xFFEEF2FF);
  static const black = Color(0xFF0A0A0A);
  static const white = Color(0xFFFFFFFF);

  final bool dark;
  const _Pal(this.dark);

  Color get bg => dark ? black : white;
  Color get surface => dark ? const Color(0xFF141414) : white;
  Color get text => dark ? white : black;
  Color get muted => dark ? white.withValues(alpha: 0.55) : black.withValues(alpha: 0.55);
  Color get border => dark ? white.withValues(alpha: 0.12) : black.withValues(alpha: 0.10);
  Color get chip => dark ? white.withValues(alpha: 0.06) : black.withValues(alpha: 0.04);
  Color get accent => dark ? indigoLight : indigo;
  Color get accentSoft => dark ? indigo.withValues(alpha: 0.18) : indigoTint;
}

class TaskExecutionScreen extends StatefulWidget {
  final String? taskId;
  final String? assignmentId;
  final dynamic payout;
  final String? script;
  final String? clientName;
  final dynamic tatDeadline; // Timestamp from Firestore
  final int totalLeads; // Lead quota assigned to this subtask
  final TaskExecutionPreparation? preparedExecution;

  const TaskExecutionScreen({
    Key? key,
    this.taskId,
    this.assignmentId,
    this.payout,
    this.script,
    this.clientName,
    this.tatDeadline,
    this.totalLeads = 0,
    this.preparedExecution,
  }) : super(key: key);

  bool get simulateQaManualCall =>
      kDebugMode &&
      const bool.fromEnvironment('QA_SIMULATE_MANUAL_CALLS') &&
      (taskId == 'CLIE-QARE-2177' || taskId == 'CLIE-QARE-2615');

  @override
  State<TaskExecutionScreen> createState() => _TaskExecutionScreenState();
}

class _TaskExecutionScreenState extends State<TaskExecutionScreen>
    with SingleTickerProviderStateMixin {
  final user = FirebaseAuth.instance.currentUser;
  final _notesCtrl = TextEditingController();

  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _isConnectingCall = false;
  bool _isCallActive = false;
  bool _activeCallEnded = false;
  bool _taskStarted = false;
  bool _showSuccessCard = false;

  Map<String, dynamic>? _currentLead;
  String? _currentLeadId;
  int _leadsProcessed = 0;
  int _totalLeads = 0;
  String? _errorMessage;
  final Map<String, String> _guidance = {};
  bool _guidanceLoadFailed = false;

  int _callSeconds = 0;
  Timer? _callTimer;
  String? _selectedOutcome;
  DateTime? _requeueAt;
  String? _activeCallSid; // Exotel Call SID for recording lookup
  String? _activeCallId; // Firestore calls/{id} doc for the active Exotel call
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _callSubscription;

  // ── TAT countdown ─────────────────────────────────────
  Timer? _tatTimer;
  Duration _tatRemaining = Duration.zero;
  bool _isTatOverdue = false;

  late AnimationController _fadeCtrl;

  final _outcomes = [
    {
      'value': 'interested',
      'label': 'Interested',
      'icon': LucideIcons.thumbsUp,
    },
    {
      'value': 'not_interested',
      'label': 'Not Interested',
      'icon': LucideIcons.thumbsDown,
    },
    {
      'value': 'callback',
      'label': 'Callback',
      'icon': LucideIcons.phoneForwarded,
    },
    {
      'value': 'no_answer',
      'label': 'No Answer',
      'icon': LucideIcons.phoneMissed,
    },
    {
      'value': 'wrong_number',
      'label': 'Wrong Number',
      'icon': LucideIcons.ban,
    },
  ];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
    final prepared = widget.preparedExecution;
    if (prepared == null) {
      _loadLeads();
    } else {
      _applyPreparedExecution(prepared);
      _isLoading = false;
    }
  }

  void _initTatTimer(dynamic raw) {
    _tatTimer?.cancel();
    if (raw == null) return;
    DateTime deadline;
    if (raw is Timestamp) {
      deadline = raw.toDate();
    } else {
      return;
    }
    _updateTatRemaining(deadline);
    _tatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _updateTatRemaining(deadline);
    });
  }

  void _updateTatRemaining(DateTime deadline) {
    final diff = deadline.difference(DateTime.now());
    setState(() {
      _tatRemaining = diff.isNegative ? Duration.zero : diff;
      _isTatOverdue = diff.isNegative;
    });
  }

  String _formatTat(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _callTimer?.cancel();
    _callSubscription?.cancel();
    _tatTimer?.cancel();
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLeads() async {
    try {
      final taskId = widget.taskId;
      final assignmentId = widget.assignmentId;
      if (taskId == null || taskId.isEmpty) {
        throw StateError('A task is required.');
      }
      if (assignmentId == null || assignmentId.isEmpty) {
        throw StateError('A valid assignment ID is required.');
      }
      final prepared = await TaskService().prepareTaskExecution(
        taskId: taskId,
        assignmentId: assignmentId,
        fallbackScript: widget.script,
      );
      if (!mounted) return;
      _applyPreparedExecution(prepared);
    } catch (e) {
      debugPrint('Error loading leads: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _currentLead = null;
          _currentLeadId = null;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyPreparedExecution(TaskExecutionPreparation prepared) {
    _guidance
      ..clear()
      ..addAll(prepared.guidance);
    _guidanceLoadFailed = prepared.guidanceLoadFailed;

    final progress = prepared.progress;
    final deadline = progress['tatDeadline'] as num?;
    if (deadline != null) {
      final value = DateTime.fromMillisecondsSinceEpoch(deadline.toInt());
      final diff = value.difference(DateTime.now());
      _tatRemaining = diff.isNegative ? Duration.zero : diff;
      _isTatOverdue = diff.isNegative;
      _tatTimer?.cancel();
      _tatTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) _updateTatRemaining(value);
      });
    }

    _leadsProcessed = (progress['leadsProcessed'] as num).toInt();
    _totalLeads = (progress['totalLeads'] as num).toInt();
    _currentLead = progress['lead'] == null
        ? null
        : Map<String, dynamic>.from(progress['lead'] as Map);
    _currentLeadId = _currentLead?['id'] as String?;
    _errorMessage = _isTatOverdue
        ? 'This assignment has exceeded its TAT.'
        : !['active', 'in_progress', 'completed'].contains(progress['status'])
            ? 'This assignment is no longer active.'
            : null;
    _notesCtrl.clear();
    _selectedOutcome = null;
    _requeueAt = null;
    _callSeconds = 0;
    _isCallActive = false;
    _activeCallEnded = false;
    _activeCallSid = null;
    _activeCallId = null;
  }

  Future<void> _fetchNextLead() async {
    await _callSubscription?.cancel();
    _callSubscription = null;
    try {
      if (mounted) setState(() => _errorMessage = null);
      final taskId = widget.taskId;
      final assignmentId = widget.assignmentId;
      if (taskId == null || assignmentId == null) {
        throw StateError('A task and assignment are required.');
      }
      final progress = await TaskService().claimTaskAssignmentLead(
        taskId: taskId,
        assignmentId: assignmentId,
      );
      if (!mounted) return;
      final deadline = progress['tatDeadline'] as num?;
      _initTatTimer(deadline == null ? null : Timestamp.fromMillisecondsSinceEpoch(deadline.toInt()));
      setState(() {
        _leadsProcessed = (progress['leadsProcessed'] as num).toInt();
        _totalLeads = (progress['totalLeads'] as num).toInt();
        _currentLead = progress['lead'] == null ? null : Map<String, dynamic>.from(progress['lead'] as Map);
        _currentLeadId = _currentLead?['id'] as String?;
        _errorMessage = _isTatOverdue ? 'This assignment has exceeded its TAT.'
            : !['active', 'in_progress', 'completed'].contains(progress['status'])
                ? 'This assignment is no longer active.' : null;
        _notesCtrl.clear();
        _selectedOutcome = null;
        _requeueAt = null;
        _callSeconds = 0;
        _isCallActive = false;
        _activeCallEnded = false;
        _activeCallSid = null;
        _activeCallId = null;
      });
    } catch (e) {
      debugPrint('Error fetching next lead: $e');
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _currentLead = null;
          _currentLeadId = null;
        });
      }
    }
  }

  Future<void> _startCall() async {
    if (widget.simulateQaManualCall) return;
    final customerPhone = _currentLead?['phone'];
    if (customerPhone == null) return;

    setState(() {
      _isConnectingCall = true;
      _activeCallEnded = false;
    });

    DocumentReference<Map<String, dynamic>>? callRef;

    try {
      // Exotel bridges the worker's phone with the customer's, masking both
      // behind the ExoPhone. The backend holds the Exotel credentials — the app
      // only creates the call record and asks the backend to start the call.
      callRef = FirebaseFirestore.instance.collection('calls').doc();
      await callRef.set({
        'callId': callRef.id,
        'taskId': widget.taskId,
        'assignmentId': widget.assignmentId,
        'userId': user!.uid,
        'leadId': _currentLeadId,
        'customerPhone': customerPhone,
        'status': 'initiated',
        'recordingUrl': null,
        'exotelCallSid': null,
        'duration': 0,
        'startedAt': FieldValue.serverTimestamp(),
        'endedAt': null,
      });

      if (!mounted) return;
      setState(() => _activeCallId = callRef!.id);
      _watchCall(callRef);

      final idToken = await user!.getIdToken();
      final response = await http.post(
        Uri.parse('${AppConstants.baseUrl}/start-call'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'callId': callRef.id,
          'userId': user!.uid,
          'taskId': widget.taskId,
          'assignmentId': widget.assignmentId,
          'leadId': _currentLeadId,
          'customerPhone': customerPhone,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        final errorBody = jsonDecode(response.body);
        throw Exception(errorBody['error'] ?? 'Failed to connect');
      }

      final resultData = jsonDecode(response.body) as Map<String, dynamic>;

      if (mounted) {
        // Capture the Exotel Call SID so we can look up the recording later.
        final callSid = resultData['callSid'] as String?;
        setState(() {
          _isConnectingCall = false;
          _isCallActive = !_activeCallEnded;
          _taskStarted = true;
          if (callSid != null) _activeCallSid = callSid;
        });

        if (!_activeCallEnded) _ensureCallTimer();
      }
    } catch (e) {
      Map<String, dynamic>? callData;
      if (callRef != null) {
        try {
          callData = (await callRef.get()).data();
          _applyCallUpdate(callData);
        } catch (_) {
          // The live listener can still reconcile a later provider update.
        }
      }
      if (!mounted || CallLifecycle.wasAccepted(callData)) return;

      if (CallLifecycle.status(callData) == 'starting') {
        SnackBarUtils.showInfo(
          'Exotel is still confirming the call. This screen will update automatically.',
        );
      } else {
        setState(() => _isConnectingCall = false);
        SnackBarUtils.showError('Failed to connect call: $e');
      }
    }
  }

  void _watchCall(DocumentReference<Map<String, dynamic>> callRef) {
    _callSubscription?.cancel();
    _callSubscription = callRef.snapshots().listen(
      (snapshot) {
        if (!mounted || _activeCallId != callRef.id) return;
        _applyCallUpdate(snapshot.data());
      },
      onError: (Object error) {
        debugPrint('Error watching Exotel call ${callRef.id}: $error');
      },
    );
  }

  void _applyCallUpdate(Map<String, dynamic>? callData) {
    if (!mounted || callData == null) return;

    final accepted = CallLifecycle.wasAccepted(callData);
    final terminal = CallLifecycle.isTerminal(callData);
    final providerDuration = CallLifecycle.duration(callData);
    final callSid = callData['exotelCallSid']?.toString();

    if (!accepted && !terminal) return;

    setState(() {
      _isConnectingCall = false;
      if (terminal) _activeCallEnded = true;
      _isCallActive = accepted && !terminal;
      if (accepted) {
        _taskStarted = true;
        if (callSid != null && callSid.isNotEmpty) _activeCallSid = callSid;
      }
      if (providerDuration > _callSeconds) _callSeconds = providerDuration;
    });

    if (terminal) {
      _callTimer?.cancel();
      _callTimer = null;
    } else if (accepted) {
      _ensureCallTimer();
    }
  }

  void _ensureCallTimer() {
    if (_callTimer?.isActive == true) return;
    _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) setState(() => _callSeconds++);
    });
  }

  void _endCall() {
    _callTimer?.cancel();
    _callTimer = null;
    // Best-effort: ask the backend to hang up the Exotel legs. The call also
    // ends naturally when the worker/customer hang up their phones.
    final callId = _activeCallId;
    if (callId != null && !widget.simulateQaManualCall) {
      user!.getIdToken().then((idToken) {
        http.post(
          Uri.parse('${AppConstants.baseUrl}/end-call'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({'callId': callId, 'userId': user!.uid}),
        ).timeout(const Duration(seconds: 10));
      }).catchError((_) {/* non-critical */});
    }
    setState(() {
      _isCallActive = false;
    });
  }

  Future<void> _startManualCall() async {
    final customerPhone = _currentLead?['phone'];
    if (customerPhone == null) return;
    
    final uri = Uri.parse('tel:$customerPhone');
    try {
      if (!widget.simulateQaManualCall) await launchUrl(uri);
      if (mounted) {
        setState(() {
          if (widget.simulateQaManualCall) {
            _activeCallId = null;
            _activeCallSid = null;
          }
          _isCallActive = true;
          _taskStarted = true;
        });
        
        _callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          if (mounted) setState(() => _callSeconds++);
        });
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError('Could not launch native dialer: $e');
      }
    }
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool get _isRequeueOutcome =>
      _selectedOutcome == 'callback' || _selectedOutcome == 'no_answer';

  Future<void> _pickRequeueAt() async {
    final now = DateTime.now();
    final initial = _requeueAt ?? now.add(const Duration(hours: 2));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 364)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (selected.isBefore(DateTime.now().add(const Duration(minutes: 1)))) {
      SnackBarUtils.showInfo('Choose a return time at least 1 minute from now.');
      return;
    }
    if (selected.isAfter(DateTime.now().add(const Duration(days: 365)))) {
      SnackBarUtils.showInfo('Choose a return time within 365 days.');
      return;
    }
    setState(() => _requeueAt = selected);
  }

  Future<void> _submitLead() async {
    if (_selectedOutcome == null) {
      SnackBarUtils.showInfo('Please select a call outcome');
      return;
    }

    if (_isRequeueOutcome &&
        (_requeueAt == null ||
            _requeueAt!.isBefore(DateTime.now().add(const Duration(minutes: 1))))) {
      SnackBarUtils.showInfo('Set a return time at least 1 minute from now.');
      return;
    }

    if (_callSeconds < 5 && _selectedOutcome != 'no_answer' && _selectedOutcome != 'wrong_number') {
      SnackBarUtils.showInfo('Minimum 5 seconds call duration required');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Submission is server-authoritative: the submitTaskWork callable
      // re-checks campaign pause state, funds, and lead ownership, sets the
      // payout, writes the submission, and updates the lead status.
      final callable = FirebaseFunctions.instance.httpsCallable('submitTaskWork');
      final result = await callable.call(<String, dynamic>{
        'taskId': widget.taskId,
        'assignmentId': widget.assignmentId,
        'leadId': _currentLeadId,
        'outcome': _selectedOutcome,
        if (_requeueAt != null) 'requeueAt': _requeueAt!.millisecondsSinceEpoch,
        'notes': widget.simulateQaManualCall
          ? 'QA SIMULATION: no call was placed; duration is a simulated timer.\n${_notesCtrl.text.trim()}'.trimRight()
          : _notesCtrl.text.trim(),
        'callDuration': _callSeconds,
        'callSid': _activeCallSid,
        'callId': _activeCallId,
        'workerName': user?.displayName ?? user?.email ?? 'Unknown Employee',
      });

      if (mounted) {
        setState(() {
          _leadsProcessed = (result.data['leadsProcessed'] as num).toInt();
          _showSuccessCard = true;
        });
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) {
        SnackBarUtils.showError(e.message ?? 'Failed to submit.');
      }
    } catch (e) {
      if (mounted) {
        SnackBarUtils.showError('Failed to submit: $e');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showCompletionDialog() {
    final p = _Pal(Theme.of(context).brightness == Brightness.dark);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: p.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_Pal.indigo, _Pal.indigoDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.checkCircle, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 20),
              Text('Task Complete!',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: p.text)),
              const SizedBox(height: 8),
              Text('All leads have been processed.',
                  textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
              const SizedBox(height: 24),
              _filledButton(
                p,
                label: 'Back to Dashboard',
                icon: LucideIcons.home,
                onPressed: () {
                  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.dashboard, (route) => false);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _goToNextLead() async {
    setState(() {
      _showSuccessCard = false;
      _taskStarted = false;
      _isLoading = true;
    });
    await _fetchNextLead();
    if (mounted) setState(() => _isLoading = false);
    if (_currentLead == null && _errorMessage == null && _totalLeads > 0 &&
      _leadsProcessed >= _totalLeads && mounted) {
      if (mounted) {
        SnackBarUtils.showSuccess('Task completed successfully! 🎉');
        _showCompletionDialog();
      }
    } else if (mounted) {
      SnackBarUtils.showSuccess('Lead processed successfully.');
    }
  }

  // ── Shared UI helpers ─────────────────────────────────

  /// Tall, fixed header with rounded bottom corners. It lives outside the
  /// scroll view, so it stays constant while the body scrolls.
  /// Shows: back button, title, TAT timer and lead progress.
  Widget _buildHeader(_Pal p, {String? title, bool showStats = true}) {
    final topInset = MediaQuery.of(context).padding.top;

    // TAT chip colours (on the indigo header)
    final bool tatWarn = !_isTatOverdue && _tatRemaining.inMinutes < 30;
    final Color tatBg = _isTatOverdue
        ? _Pal.black
        : tatWarn
            ? Colors.white
            : Colors.white.withValues(alpha: 0.18);
    final Color tatFg = _isTatOverdue
        ? Colors.white
        : tatWarn
            ? _Pal.indigoDeep
            : Colors.white;

    final double? progressValue = _totalLeads > 0
        ? (_leadsProcessed / _totalLeads).clamp(0.0, 1.0)
        : null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(8, topInset + 8, 16, showStats ? 22 : 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_Pal.indigo, _Pal.indigoDeep],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(32),
            bottomRight: Radius.circular(32),
          ),
          boxShadow: [
            BoxShadow(
              color: _Pal.indigo.withValues(alpha: p.dark ? 0.35 : 0.30),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: back + title + TAT timer
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
                  splashRadius: 22,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title ?? 'Task Execution',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      if (showStats)
                        Text(
                          'Task Execution',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ),
                if (showStats && widget.tatDeadline != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: tatBg,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _isTatOverdue ? LucideIcons.alertCircle : LucideIcons.timer,
                          size: 14,
                          color: tatFg,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _isTatOverdue ? 'OVERDUE' : _formatTat(_tatRemaining),
                          style: TextStyle(
                            color: tatFg,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            // Row 2: progress
            if (showStats) ...[
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            _totalLeads > 0
                                ? 'Progress: $_leadsProcessed / $_totalLeads leads done'
                                : 'Progress: $_leadsProcessed leads done',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            _totalLeads > 0
                                ? '${(_leadsProcessed + (_showSuccessCard ? 0 : 1)).clamp(0, _totalLeads)}/$_totalLeads'
                                : '${_leadsProcessed + 1} done',
                            style: const TextStyle(
                              color: _Pal.indigoDeep,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: progressValue,
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _filledButton(
    _Pal p, {
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
    bool loading = false,
    Color? background,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background ?? _Pal.indigo,
          foregroundColor: Colors.white,
          disabledBackgroundColor: p.dark ? Colors.white12 : Colors.black12,
          disabledForegroundColor: p.dark ? Colors.white38 : Colors.black38,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              Icon(icon, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(_Pal p, String text) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: p.muted,
        fontWeight: FontWeight.w700,
        fontSize: 11,
        letterSpacing: 1.2,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final p = _Pal(isDark);

    if (_isLoading) {
      return Scaffold(
        backgroundColor: p.bg,
      );
    }

    if (_currentLead == null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Column(
          children: [
            _buildHeader(p, showStats: false),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(color: p.accentSoft, shape: BoxShape.circle),
                        child: Icon(
                          _errorMessage != null ? LucideIcons.alertCircle : LucideIcons.inbox,
                          size: 38,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        _errorMessage ??
                            (_totalLeads > 0 && _leadsProcessed >= _totalLeads
                                ? 'All $_totalLeads leads processed'
                                : 'No leads to process'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(foregroundColor: p.accent),
                        child: const Text('Go Back', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          // Fixed header (does not scroll)
          _buildHeader(p, title: widget.clientName ?? 'Execution'),
          // Scrollable content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.screenPaddingH),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  _buildLeadInfoCard(p),
                  const SizedBox(height: 16),
                  for (final entry in _guidance.entries) ...[
                    _buildScriptCard(p, entry.key, entry.value),
                    const SizedBox(height: 12),
                  ],
                  if (_guidanceLoadFailed || _guidance.isEmpty)
                    Text(
                      _guidanceLoadFailed
                          ? 'Unable to load task instructions. Reopen this task to retry.'
                          : 'No instructions or call script provided for this task.',
                      style: TextStyle(color: p.muted),
                    ),
                  const SizedBox(height: 16),
                  _buildCallSection(p),
                  const SizedBox(height: 24),
                  _buildOutcomeSection(p),
                  const SizedBox(height: 24),
                  _buildNotesSection(p),
                  const SizedBox(height: 24),
                  if (_showSuccessCard)
                    _buildSubmitSuccessCard(p)
                  else
                    _filledButton(
                      p,
                      label: _isTatOverdue
                          ? 'Time Expired (TAT Overdue)'
                          : (_isSubmitting ? 'Submitting...' : 'Submit & Next'),
                      icon: LucideIcons.send,
                      loading: _isSubmitting,
                      onPressed: (!_taskStarted || _isSubmitting || _isTatOverdue) ? null : _submitLead,
                    ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeadInfoCard(_Pal p) {
    final name = _currentLead?['name'] ?? 'Unknown';
    final rawPhone = _currentLead?['phone'] ?? 'N/A';
    final phone = rawPhone != 'N/A' ? StringUtils.maskPhoneNumber(rawPhone) : rawPhone;
    final bool isRequeued = _currentLead?['isRequeued'] == true;
    final String? requeueReason = _currentLead?['requeueReason'] as String?;
    final int requeueCount = (_currentLead?['requeueCount'] as int?) ?? 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isRequeued ? _Pal.indigo : p.border, width: isRequeued ? 1.5 : 1),
        boxShadow: p.dark
            ? null
            : [
                BoxShadow(
                  color: _Pal.black.withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Retry badge — only shown when this lead was previously unanswered/callback
          if (isRequeued) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: p.accentSoft,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.refreshCw, size: 13, color: p.accent),
                  const SizedBox(width: 5),
                  Text(
                    'Retry Call #$requeueCount'
                    '${requeueReason == "no_answer" ? " — No Answer" : requeueReason == "callback" ? " — Callback" : ""}',
                    style: TextStyle(
                      color: p.accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_Pal.indigo, _Pal.indigoDeep],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(children: [
                    Icon(LucideIcons.phone, size: 12, color: p.muted),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        phone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 13),
                      ),
                    ),
                  ]),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScriptCard(_Pal p, String title, String text) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: 4,
            decoration: const BoxDecoration(
              color: _Pal.indigo,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(LucideIcons.fileText, size: 15, color: p.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                SelectableText(text, style: TextStyle(fontSize: 14, color: p.text, height: 1.55)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _buildCallSection(_Pal p) {
    final bool active = _isCallActive;
    final Color fg = active ? Colors.white : p.text;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: active
            ? const LinearGradient(
                colors: [_Pal.indigo, _Pal.indigoDeep],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: active ? null : p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: active ? Colors.transparent : p.border),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: active ? Colors.white.withValues(alpha: 0.18) : p.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(
              active ? LucideIcons.phoneCall : LucideIcons.phone,
              size: 22,
              color: active ? Colors.white : p.accent,
            ),
          ),
          const SizedBox(width: 14),
          Text(
            _formatDuration(_callSeconds),
            style: TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.w800,
              color: fg,
              fontFamily: 'monospace',
            ),
          ),
        ]),
        const SizedBox(height: 20),
        if (!_isCallActive && !_taskStarted)
          Column(
            children: [
              _filledButton(
                p,
                onPressed: (widget.simulateQaManualCall || _isConnectingCall || _isTatOverdue) ? null : _startCall,
                icon: LucideIcons.phoneCall,
                loading: _isConnectingCall,
                label: widget.simulateQaManualCall
                    ? 'Exotel disabled for QA'
                    : (_isTatOverdue
                        ? 'TAT Overdue'
                        : (_isConnectingCall ? 'Dialing your phone...' : 'Connect via Exotel')),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: (_isConnectingCall || _isTatOverdue) ? null : _startManualCall,
                  icon: const Icon(LucideIcons.smartphone, size: 18),
                  label: Text(
                    widget.simulateQaManualCall ? 'Simulate Manual Call (QA)' : 'Manual Call (Fallback)',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.text,
                    side: BorderSide(color: p.dark ? Colors.white30 : _Pal.black, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ],
          ),
        if (_isCallActive)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _endCall,
              icon: const Icon(LucideIcons.phoneOff, size: 18),
              label: const Text('End Call', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              style: ElevatedButton.styleFrom(
                backgroundColor: _Pal.black,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _buildOutcomeSection(_Pal p) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel(p, 'Call Outcome'),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _outcomes.map((o) {
          final selected = _selectedOutcome == o['value'];
          return GestureDetector(
            onTap: () => setState(() {
              _selectedOutcome = o['value'] as String;
              if (!_isRequeueOutcome) _requeueAt = null;
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: selected ? _Pal.indigo : p.surface,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: selected ? _Pal.indigo : p.border),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(o['icon'] as IconData, size: 14, color: selected ? Colors.white : p.muted),
                const SizedBox(width: 6),
                Text(
                  o['label'] as String,
                  style: TextStyle(
                    color: selected ? Colors.white : p.text,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ]),
            ),
          );
        }).toList(),
      ),
      if (_isRequeueOutcome) ...[
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _pickRequeueAt,
            icon: const Icon(LucideIcons.calendarClock, size: 18),
            label: Text(
              _requeueAt == null
                  ? 'Set retry time'
                  : '${MaterialLocalizations.of(context).formatMediumDate(_requeueAt!)} at ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(_requeueAt!))}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.accent,
              side: const BorderSide(color: _Pal.indigo, width: 1.2),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Only this lead will return for retry at the selected time under the same task.',
          style: TextStyle(color: p.muted, fontSize: 12),
        ),
      ],
    ]);
  }

  Widget _buildNotesSection(_Pal p) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c, width: w),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionLabel(p, 'Call Notes (Optional)'),
      const SizedBox(height: 12),
      TextField(
        controller: _notesCtrl,
        maxLines: 3,
        cursorColor: _Pal.indigo,
        style: TextStyle(color: p.text),
        decoration: InputDecoration(
          hintText: 'Enter any specific details about the conversation...',
          hintStyle: TextStyle(color: p.muted.withValues(alpha: 0.7)),
          filled: true,
          fillColor: p.surface,
          contentPadding: const EdgeInsets.all(16),
          border: border(p.border),
          enabledBorder: border(p.border),
          focusedBorder: border(_Pal.indigo, 1.8),
        ),
      ),
    ]);
  }

  Widget _buildSubmitSuccessCard(_Pal p) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: p.accentSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Pal.indigo.withValues(alpha: 0.3)),
      ),
      child: Column(children: [
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(color: _Pal.indigo, shape: BoxShape.circle),
          child: const Icon(LucideIcons.check, color: Colors.white, size: 32),
        ),
        const SizedBox(height: 14),
        Text('Submission Received!',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: p.text)),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _goToNextLead,
            style: ElevatedButton.styleFrom(
              backgroundColor: _Pal.black,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Next Lead', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        ),
      ]),
    );
  }
}
