import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Consent gate for Meta's automatic install and launch attribution events.
///
/// No consent is stored by default. A consent UI must call [setConsent] only
/// after the user has made an informed choice and the required disclosures are
/// in place. This service does not log purchases or custom events.
class MetaAttributionService {
  MetaAttributionService._();

  static const _channel = MethodChannel('in.sherize.app/meta_attribution');
  static const _consentKey = 'meta_attribution_consent_granted';
  // Production activation remains off until the privacy and Meta dashboard
  // review is approved. Consent UI and preference management work meanwhile.
  static const bool productionActivationEnabled =
      bool.fromEnvironment('ENABLE_META_ATTRIBUTION', defaultValue: false);

  /// `null` means the user has not made a choice on this installation.
  static Future<bool?> getConsent() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getBool(_consentKey);
  }

  /// Restores a prior explicit choice. An absent setting remains disabled.
  static Future<void> restoreConsent() async {
    if (defaultTargetPlatform != TargetPlatform.android ||
        !productionActivationEnabled) {
      return;
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      if (preferences.getBool(_consentKey) == true) {
        await _channel.invokeMethod<void>(
          'setAttributionConsent',
          const {'granted': true},
        );
      }
    } on PlatformException catch (error) {
      debugPrint('Meta attribution consent restore skipped: ${error.code}');
    } on MissingPluginException {
      // Meta attribution is Android-only; other platforms remain unaffected.
    } catch (error) {
      // A preference or native SDK failure must never prevent Sherize startup.
      debugPrint('Meta attribution consent restore failed closed: $error');
    }
  }

  /// Applies an explicit user choice from a consent screen.
  static Future<void> setConsent(bool granted) async {
    final preferences = await SharedPreferences.getInstance();
    if (defaultTargetPlatform != TargetPlatform.android ||
        !productionActivationEnabled) {
      await preferences.setBool(_consentKey, granted);
      return;
    }
    if (!granted) {
      // Persist withdrawal first. If the process stops before the native
      // revocation completes, the next cold start still will not initialize
      // Meta because the restored choice is already false.
      await preferences.setBool(_consentKey, false);
      await _channel.invokeMethod<void>(
        'setAttributionConsent',
        const {'granted': false},
      );
      return;
    }
    await _channel.invokeMethod<void>(
      'setAttributionConsent',
      const {'granted': true},
    );
    await preferences.setBool(_consentKey, true);
  }
}
