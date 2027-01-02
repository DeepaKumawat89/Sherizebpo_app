import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:human_bpo/services/meta_attribution_service.dart';
import 'package:human_bpo/widgets/meta_attribution_consent_banner.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> showBanner(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: MetaAttributionConsentBanner(
          child: Scaffold(body: Text('App content'))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'fresh install offers equal allow and decline without blocking app',
      (tester) async {
    await showBanner(tester);
    expect(find.text('App content'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('Decline'), findsOneWidget);
    expect(await MetaAttributionService.getConsent(), isNull);
    expect(MetaAttributionService.productionActivationEnabled, isFalse);
  });

  testWidgets('acceptance persists across restart and can be withdrawn',
      (tester) async {
    await showBanner(tester);
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(await MetaAttributionService.getConsent(), isTrue);
    expect(find.text('Allow'), findsNothing);

    await showBanner(tester); // Simulates a fresh app process/widget tree.
    expect(find.text('Allow'), findsNothing);
    await MetaAttributionService.setConsent(false); // Settings withdrawal.
    expect(await MetaAttributionService.getConsent(), isFalse);
  });

  testWidgets('decline persists across restart and can later be changed',
      (tester) async {
    await showBanner(tester);
    await tester.tap(find.text('Decline'));
    await tester.pumpAndSettle();
    expect(await MetaAttributionService.getConsent(), isFalse);

    await showBanner(tester);
    expect(find.text('Decline'), findsNothing);
    await MetaAttributionService.setConsent(true); // Settings acceptance.
    expect(await MetaAttributionService.getConsent(), isTrue);
  });
}
