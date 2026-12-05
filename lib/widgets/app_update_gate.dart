import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/app_update_service.dart';

class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({
    super.key,
    required this.child,
    this.loadingChild,
    this.service,
    this.openStore,
  });

  final Widget child;
  final Widget? loadingChild;
  final AppUpdateService? service;
  final Future<bool> Function()? openStore;

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate>
    with WidgetsBindingObserver {
  static const Color _blueTop = Color(0xFF3B6CF0);
  static const Color _blueBottom = Color(0xFF2650C8);
  static const String _packageId = 'in.sherize.app';
  static const String _message =
      'A newer version of Sherize is available on Google Play. '
      'Update your app to enjoy the new features and improvements.';

  late final AppUpdateService _service;
  bool _openingStore = false;
  String _storeError = '';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AppUpdateService();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _service.init();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _service.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.service == null) _service.dispose();
    super.dispose();
  }

  Future<void> _openStore() async {
    if (_openingStore) return;
    setState(() {
      _openingStore = true;
      _storeError = '';
    });
    try {
      final opened = await (widget.openStore?.call() ??
          launchUrl(
            Uri.https(
                'play.google.com', '/store/apps/details', {'id': _packageId}),
            mode: LaunchMode.externalApplication,
          ));
      if (!opened) throw StateError('Store unavailable');
    } catch (_) {
      if (mounted) {
        setState(() =>
            _storeError = 'Could not open Google Play. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _openingStore = false);
    }
  }

  Widget _buildUpdateWindow(BuildContext context, bool mandatory) {
    final errorText = _storeError.isNotEmpty ? _storeError : _service.error;

    return PopScope(
      // Always intercept back. Mandatory: do nothing. Optional: dismiss the
      // window instead of letting back exit the app.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !mandatory) _service.dismissOptional();
      },
      child: Scaffold(
        backgroundColor: Colors.black54, // dimmed area around the window
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;

              // ---- Responsive metrics (all derived from the real card size)
              final outerPad = w < 360 ? 12.0 : 16.0;
              final cardWidth = math.min(w - outerPad * 2, 420.0);
              final compact = cardWidth < 330 || h < 560;

              // Side padding ~8% of card width (36px on a 446px card)
              final innerPad = (cardWidth * 0.082).clamp(20.0, 36.0);

              // Logo tile ~42% of card width, but never taller than 28% of
              // the screen height so it also fits short / landscape screens.
              final tileSize = math.min(
                (cardWidth * 0.42).clamp(96.0, 190.0),
                (h * 0.28).clamp(80.0, 190.0),
              );

              final titleSize = (cardWidth * 0.08).clamp(28.0, 36.0);
              final gap = compact ? 24.0 : 40.0;

              return Padding(
                padding: EdgeInsets.all(outerPad),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 420,
                      maxHeight: h - outerPad * 2,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [_blueTop, _blueBottom],
                          ),
                        ),
                        // Keep large system font sizes from breaking the layout
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: 1.3,
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                                innerPad, 12, innerPad, innerPad),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Close icon (top right) - hidden when mandatory
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: mandatory
                                      ? const SizedBox(height: 40)
                                      : Transform.translate(
                                          offset: Offset(innerPad - 10, -6),
                                          child: Semantics(
                                            label: 'Close',
                                            button: true,
                                            child: IconButton(
                                              onPressed:
                                                  _service.dismissOptional,
                                              icon: const Icon(LucideIcons.x),
                                              iconSize: 18,
                                              style: IconButton.styleFrom(
                                                backgroundColor: Colors.white,
                                                foregroundColor: Colors.black,
                                                fixedSize: const Size(36, 36),
                                                minimumSize: const Size(36, 36),
                                                padding: EdgeInsets.zero,
                                              ),
                                            ),
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 4),

                                // Logo: white mark on a darker rounded tile.
                                Center(
                                  child: Container(
                                    height: tileSize,
                                    width: tileSize,
                                    padding: EdgeInsets.zero,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.13),
                                      borderRadius: BorderRadius.circular(
                                          tileSize * 0.24),
                                    ),
                                    // Nudge: the mark sits slightly low/right
                                    // inside the PNG canvas.
                                    child: Transform.translate(
                                      offset: Offset(
                                          -tileSize * 0.012, -tileSize * 0.04),
                                      child: Image.asset(
                                        'assets/images/app_update_logo.png',
                                        fit: BoxFit.cover,
                                        semanticLabel: 'Sherize',
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: gap),

                                // Title
                                Semantics(
                                  header: true,
                                  child: Text(
                                    mandatory
                                        ? 'Update\nRequired'
                                        : 'New Update\nAvailable',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: Colors.white,
                                      fontSize: titleSize,
                                      fontWeight: FontWeight.w700,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Message (fixed text, matches the design)
                                Text(
                                  _message,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontSize: 14,
                                    height: 1.5,
                                  ),
                                ),
                                SizedBox(height: compact ? 24 : 32),

                                // Update button: full width, label centered
                                FilledButton(
                                  onPressed: _openingStore ? null : _openStore,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(56),
                                    backgroundColor: Colors.white,
                                    foregroundColor: _blueBottom,
                                    disabledBackgroundColor: Colors.white70,
                                    disabledForegroundColor: _blueBottom,
                                    alignment: Alignment.center,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: Text(
                                    _openingStore
                                        ? 'Opening Google Play...'
                                        : 'Update App',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),

                                // Not Now (hidden when mandatory)
                                if (!mandatory) ...[
                                  const SizedBox(height: 4),
                                  Center(
                                    child: TextButton(
                                      onPressed: _service.dismissOptional,
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(64, 44),
                                      ),
                                      child: const Text(
                                        'Not Now',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ),
                                ],

                                // Error + retry (only shown when something failed)
                                if (errorText.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Semantics(
                                    liveRegion: true,
                                    child: Center(
                                      child: Text(
                                        errorText,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Color(0xFFFFD1D1),
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Center(
                                    child: TextButton(
                                      onPressed: _service.checking
                                          ? null
                                          : _service.refresh,
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        disabledForegroundColor: Colors.white70,
                                        minimumSize: const Size(64, 44),
                                      ),
                                      child: Text(_service.checking
                                          ? 'Checking...'
                                          : 'Check again'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _service,
        builder: (context, _) {
          final requirement = _service.requirement;
          final blocked =
              !_service.ready || requirement != AppUpdateRequirement.none;
          final mandatory = requirement == AppUpdateRequirement.required;
          return Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: blocked,
                child: ExcludeSemantics(
                  excluding: blocked,
                  child: IgnorePointer(ignoring: blocked, child: widget.child),
                ),
              ),
              if (!_service.ready)
                widget.loadingChild ??
                    const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    )
              else if (blocked)
                _buildUpdateWindow(context, mandatory),
            ],
          );
        },
      );
}
