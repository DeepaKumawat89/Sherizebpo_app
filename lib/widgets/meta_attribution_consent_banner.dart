import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_sizes.dart';
import '../services/meta_attribution_service.dart';

/// A non-modal, dismissible-choice prompt. The rest of Sherize stays usable.
class MetaAttributionConsentBanner extends StatefulWidget {
  const MetaAttributionConsentBanner({super.key, required this.child});

  final Widget child;

  @override
  State<MetaAttributionConsentBanner> createState() =>
      _MetaAttributionConsentBannerState();
}

class _MetaAttributionConsentBannerState
    extends State<MetaAttributionConsentBanner> {
  bool _loaded = false;
  bool? _consent;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final choice = await MetaAttributionService.getConsent();
      if (mounted) {
        setState(() {
          _consent = choice;
          _loaded = true;
        });
      }
    } catch (_) {
      // Fail closed: keep Meta off and let the user continue using Sherize.
      if (mounted) {
        setState(() {
          _consent = null;
          _loaded = true;
        });
      }
    }
  }

  Future<void> _choose(bool granted) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await MetaAttributionService.setConsent(granted);
      if (mounted) {
        setState(() {
          _consent = granted;
          _saving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text(
              'Your choice could not be saved. Meta attribution remains off.'),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_loaded && _consent == null)
          Positioned(
            left: AppSizes.md,
            right: AppSizes.md,
            bottom: AppSizes.md,
            child: SafeArea(
              top: false,
              child: Material(
                color: Theme.of(context).cardColor,
                elevation: 12,
                borderRadius: BorderRadius.circular(AppSizes.radiusXl),
                child: Semantics(
                  container: true,
                  label: 'Optional Meta advertising attribution consent',
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(LucideIcons.shieldCheck,
                              color: AppColors.primary),
                          const SizedBox(width: AppSizes.sm),
                          Expanded(
                              child: Text('Advertising attribution',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700))),
                        ]),
                        const SizedBox(height: AppSizes.sm),
                        const Text(
                            'If enabled for this app release, Meta can measure app installs and launches and receive related app event and device information, including the Android Advertising ID when available. Attribution is off by default until Sherize enables it for an approved release. You can change your choice in Settings.'),
                        const SizedBox(height: AppSizes.md),
                        Row(children: [
                          Expanded(
                              child: OutlinedButton(
                            onPressed: _saving
                                ? null
                                : () => unawaited(_choose(false)),
                            child: const Text('Decline'),
                          )),
                          const SizedBox(width: AppSizes.sm),
                          Expanded(
                              child: FilledButton(
                            onPressed:
                                _saving ? null : () => unawaited(_choose(true)),
                            child: const Text('Allow'),
                          )),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
