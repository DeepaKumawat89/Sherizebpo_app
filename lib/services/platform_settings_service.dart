import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Service to stream and provide global platform settings to the app.
class PlatformSettingsService extends ChangeNotifier {
  PlatformSettingsService({FirebaseAuth? auth}) : _auth = auth;

  final FirebaseAuth? _auth;
  StreamSubscription<String?>? _authSub;
  int _session = 0;
  bool _maintenanceCheckStarted = false;
  double _minWithdrawalAmount = 100.0;
  double _platformCommission = 10.0;
  double _maxTaskPayout = 500.0;
  bool _maintenanceMode = false;
  bool _earningsSystemEnabled = true;
  String _announcement = '';
  bool _isCheckingMaintenanceStatus = false;

  bool _isInitialized = false;
  StreamSubscription<DocumentSnapshot>? _sub;

  double get minWithdrawalAmount => _minWithdrawalAmount;
  double get platformCommission => _platformCommission;
  double get maxTaskPayout => _maxTaskPayout;
  bool get maintenanceMode => _maintenanceMode;

  /// Global switch (super-admin controlled) for the worker earnings system.
  /// When `false`, all per-lead amounts, wallet balances, earnings screens and
  /// the Earnings tab are hidden from workers. Backend accrual keeps running,
  /// so flipping this back to `true` restores everything with history intact.
  bool get earningsSystemEnabled => _earningsSystemEnabled;
  String get announcement => _announcement;
  bool get isInitialized => _isInitialized;
  bool get isCheckingMaintenanceStatus => _isCheckingMaintenanceStatus;

  void init([FirebaseFirestore? firestore]) {
    if (_authSub != null) return;
    final db = firestore ?? FirebaseFirestore.instance;
    _authSub = (_auth ?? FirebaseAuth.instance)
        .authStateChanges()
        .map((user) => user?.uid)
        .distinct()
        .listen((userId) {
      final session = ++_session;
      _sub?.cancel();
      _sub = null;
      _minWithdrawalAmount = 100.0;
      _platformCommission = 10.0;
      _maxTaskPayout = 500.0;
      _earningsSystemEnabled = true;
      _announcement = '';
      _isInitialized = userId == null;
      notifyListeners();
      if (userId == null) return;
      if (!_maintenanceCheckStarted) {
        _maintenanceCheckStarted = true;
        unawaited(checkNow(db));
      }
      _listenToSettings(db, session);
    });
  }

  void _listenToSettings(FirebaseFirestore db, int session) {
    _sub = db.collection('platform_settings').doc('main').snapshots().listen(
        (doc) {
      if (session != _session) return;
      if (doc.exists && doc.data() != null) {
        _applySettings(doc.data()!);
      } else {
        _applySettings(const {});
      }
      _isInitialized = true;
      notifyListeners();
    }, onError: (err) {
      if (session != _session) return;
      debugPrint('Error listening to platform_settings: $err');
      // On permission denied or error, we still consider it "initialized" so it doesn't block the app.
      if (!_isInitialized) {
        _isInitialized = true;
        notifyListeners();
      }
    });
  }

  /// Reads the dedicated maintenance gate. Called once during Splash and again
  /// only when the user explicitly checks the maintenance status.
  Future<void> checkNow([FirebaseFirestore? firestore]) async {
    if (_isCheckingMaintenanceStatus) return;

    _isCheckingMaintenanceStatus = true;
    notifyListeners();
    try {
      final doc = await (firestore ?? FirebaseFirestore.instance)
          .collection('platform_settings')
          .doc('PJGie0bgRk45MHVpPcW3')
          .get();
      _maintenanceMode = doc.data()?['Maintenancegate'] == true;
      _isInitialized = true;
    } catch (error) {
      debugPrint('Unable to refresh platform settings: $error');
    } finally {
      _isCheckingMaintenanceStatus = false;
      notifyListeners();
    }
  }

  void _applySettings(Map<String, dynamic> data) {
    _minWithdrawalAmount =
        (data['minWithdrawalAmount'] ?? 100.0).toDouble();
    _platformCommission = (data['platformCommission'] ?? 10.0).toDouble();
    _maxTaskPayout = (data['maxTaskPayout'] ?? 500.0).toDouble();
    _earningsSystemEnabled = data['earningsSystemEnabled'] ?? true;
    _announcement = data['announcement'] ?? '';
  }

  @override
  void dispose() {
    ++_session;
    _authSub?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
