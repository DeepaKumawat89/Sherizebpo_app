// import 'package:flutter/material.dart';
// import 'package:lucide_icons/lucide_icons.dart';
// import 'package:url_launcher/url_launcher.dart';
// import '../services/app_update_service.dart';

// class AppUpdateGate extends StatefulWidget {
//   const AppUpdateGate(
//       {super.key,
//       required this.child,
//       this.loadingChild,
//       this.service,
//       this.openStore});

//   final Widget child;
//   final Widget? loadingChild;
//   final AppUpdateService? service;
//   final Future<bool> Function()? openStore;

//   @override
//   State<AppUpdateGate> createState() => _AppUpdateGateState();
// }

// class _AppUpdateGateState extends State<AppUpdateGate>
//     with WidgetsBindingObserver {
//   late final AppUpdateService _service;
//   bool _openingStore = false;
//   String _storeError = '';

//   @override
//   void initState() {
//     super.initState();
//     _service = widget.service ?? AppUpdateService();
//     WidgetsBinding.instance.addObserver(this);
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       if (mounted) _service.init();
//     });
//   }

//   @override
//   void didChangeAppLifecycleState(AppLifecycleState state) {
//     if (state == AppLifecycleState.resumed) _service.refresh();
//   }

//   Future<void> _openStore() async {
//     setState(() {
//       _openingStore = true;
//       _storeError = '';
//     });
//     try {
//       final opened = await (widget.openStore?.call() ??
//           launchUrl(
//             Uri.https('play.google.com', '/store/apps/details',
//                 {'id': 'in.sherize.app'}),
//             mode: LaunchMode.externalApplication,
//           ));
//       if (!opened) throw StateError('Store unavailable');
//     } catch (_) {
//       if (mounted) {
//         setState(() =>
//             _storeError = 'Could not open Google Play. Please try again.');
//       }
//     } finally {
//       if (mounted) setState(() => _openingStore = false);
//     }
//   }

//   @override
//   void dispose() {
//     WidgetsBinding.instance.removeObserver(this);
//     if (widget.service == null) _service.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) => AnimatedBuilder(
//         animation: _service,
//         builder: (context, _) {
//           final requirement = _service.requirement;
//           final blocked =
//               !_service.ready || requirement != AppUpdateRequirement.none;
//           final mandatory = requirement == AppUpdateRequirement.required;
//           return Stack(fit: StackFit.expand, children: [
//             ExcludeFocus(
//                 excluding: blocked,
//                 child: ExcludeSemantics(
//                     excluding: blocked,
//                     child:
//                         IgnorePointer(ignoring: blocked, child: widget.child))),
//             if (!_service.ready)
//               widget.loadingChild ??
//                   const Scaffold(
//                     body: Center(child: CircularProgressIndicator()),
//                   )
//             else if (blocked)
//               Scaffold(
//                 body: SafeArea(
//                   child: Center(
//                     child: SingleChildScrollView(
//                       padding: const EdgeInsets.all(24),
//                       child: ConstrainedBox(
//                         constraints: const BoxConstraints(maxWidth: 400),
//                         child: Column(
//                             mainAxisSize: MainAxisSize.min,
//                             crossAxisAlignment: CrossAxisAlignment.stretch,
//                             children: [
//                                 Image.asset('assets/images/sherize_logo.png',
//                                     height: 72, semanticLabel: 'Sherize'),
//                                 const SizedBox(height: 32),
//                                 Text(
//                                     mandatory
//                                         ? 'Update required'
//                                         : 'Update available',
//                                     textAlign: TextAlign.center,
//                                     style: Theme.of(context)
//                                         .textTheme
//                                         .headlineSmall),
//                                 const SizedBox(height: 16),
//                                 Text(
//                                     _service.message.isNotEmpty
//                                         ? _service.message
//                                         : mandatory
//                                             ? 'Please update Sherize to continue.'
//                                             : 'A newer version of Sherize is ready.',
//                                     textAlign: TextAlign.center),
//                                 const SizedBox(height: 24),
//                                 FilledButton.icon(
//                                     onPressed:
//                                         _openingStore ? null : _openStore,
//                                     icon: const Icon(LucideIcons.download,
//                                         size: 20),
//                                     label: Text(_openingStore
//                                         ? 'Opening Google Play...'
//                                         : 'Update now')),
//                                 if (!mandatory)
//                                   TextButton(
//                                       onPressed: _service.dismissOptional,
//                                       child: const Text('Later')),
//                                 TextButton.icon(
//                                     onPressed: _service.checking
//                                         ? null
//                                         : _service.refresh,
//                                     icon: const Icon(LucideIcons.refreshCw,
//                                         size: 18),
//                                     label: Text(_service.checking
//                                         ? 'Checking...'
//                                         : 'Check again')),
//                                 if (_storeError.isNotEmpty ||
//                                     _service.error.isNotEmpty)
//                                   Text(
//                                       _storeError.isNotEmpty
//                                           ? _storeError
//                                           : _service.error,
//                                       textAlign: TextAlign.center,
//                                       style: TextStyle(
//                                           color: Theme.of(context)
//                                               .colorScheme
//                                               .error)),
//                               ]),
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//           ]);
//         },
//       );
// }


import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/app_update_service.dart';

class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate(
      {super.key,
      required this.child,
      this.loadingChild,
      this.service,
      this.openStore});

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

  Future<void> _openStore() async {
    setState(() {
      _openingStore = true;
      _storeError = '';
    });
    try {
      final opened = await (widget.openStore?.call() ??
          launchUrl(
            Uri.https('play.google.com', '/store/apps/details',
                {'id': 'in.sherize.app'}),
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.service == null) _service.dispose();
    super.dispose();
  }

  Widget _buildUpdateWindow(BuildContext context, bool mandatory) {
    final message = _service.message.isNotEmpty
        ? _service.message
        : 'A newer version of Sherize is available on Google Play. '
            'Update your app to enjoy the new features and improvements.';

    return PopScope(
      // Block Android back button when the update is mandatory
      canPop: !mandatory,
      child: Scaffold(
        backgroundColor: Colors.black54, // dimmed area around the window
        body: SafeArea(
          child: Padding(
            // Space from left / right / top / bottom
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_blueTop, _blueBottom],
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Close icon (top right) - hidden when mandatory
                          Align(
                            alignment: Alignment.centerRight,
                            child: mandatory
                                ? const SizedBox(height: 32)
                                : InkWell(
                                    onTap: _service.dismissOptional,
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      height: 32,
                                      width: 32,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(LucideIcons.x,
                                          size: 18, color: Colors.black),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 8),

                          // Illustration (replace with your own asset)
                          Center(
                            child: Image.asset(
                              'assets/images/sherize_logo.png',
                              height: 160,
                              semanticLabel: 'Sherize',
                            ),
                          ),
                          const SizedBox(height: 40),

                          // Title
                          Text(
                            mandatory
                                ? 'Update\nRequired'
                                : 'New Update\nAvailable',
                            style: Theme.of(context)
                                .textTheme
                                .displaySmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                ),
                          ),
                          const SizedBox(height: 16),

                          // Message
                          Text(
                            message,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 28),

                          // Update button (white)
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: _openingStore ? null : _openStore,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: _blueBottom,
                                disabledBackgroundColor: Colors.white70,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              child: Text(
                                _openingStore
                                    ? 'Opening Google Play...'
                                    : 'Update App',
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),

                          // Not Now (hidden when mandatory)
                          if (!mandatory)
                            Center(
                              child: TextButton(
                                onPressed: _service.dismissOptional,
                                style: TextButton.styleFrom(
                                    foregroundColor: Colors.white),
                                child: const Text('Not Now',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w600)),
                              ),
                            ),

                          // Error + retry (only shown when something failed)
                          if (_storeError.isNotEmpty ||
                              _service.error.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              _storeError.isNotEmpty
                                  ? _storeError
                                  : _service.error,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Color(0xFFFFD1D1), fontSize: 13),
                            ),
                            Center(
                              child: TextButton(
                                onPressed: _service.checking
                                    ? null
                                    : _service.refresh,
                                style: TextButton.styleFrom(
                                    foregroundColor: Colors.white),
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
          return Stack(fit: StackFit.expand, children: [
            ExcludeFocus(
                excluding: blocked,
                child: ExcludeSemantics(
                    excluding: blocked,
                    child:
                        IgnorePointer(ignoring: blocked, child: widget.child))),
            if (!_service.ready)
              widget.loadingChild ??
                  const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
            else if (blocked)
              _buildUpdateWindow(context, mandatory),
          ]);
        },
      );
}
