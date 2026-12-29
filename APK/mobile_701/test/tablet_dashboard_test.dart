import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_701/ble_client.dart';
import 'package:mobile_701/dashboard.dart';
import 'package:mobile_701/l10n/app_localizations.dart';
import 'package:mobile_701/tablet_gauge.dart';
import 'package:mobile_701/telemetry.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('coolant colors change at Fahrenheit thresholds', () {
    expect(coolantGaugeColor(159.9), coolantBlue);
    expect(coolantGaugeColor(160), coolantGreen);
    expect(coolantGaugeColor(224.9), coolantGreen);
    expect(coolantGaugeColor(225), coolantYellow);
    expect(coolantGaugeColor(239.9), coolantYellow);
    expect(coolantGaugeColor(240), coolantRed);
  });

  testWidgets('tablet option persists and preserves dashboard controls', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final ble = BleClient()
      ..status = BleStatus.connected
      ..telemetry = const Telemetry(
        rpm: 3200,
        coolantTempC: 100,
        speedKmh: 96.56064,
        fuelLiters: 8,
        fuelPercent: 62,
        mpg: 45,
        gear: 3,
      );
    Widget app() => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Dashboard(ble: ble),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(TabletGauge), findsNothing);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tablet dashboard (7-inch landscape)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(TabletGauge), findsNWidgets(3));
    final coolant = tester.getRect(find.byType(TabletGauge).at(0));
    final speed = tester.getRect(find.byType(TabletGauge).at(1));
    final rpm = tester.getRect(find.byType(TabletGauge).at(2));
    expect(speed.width, greaterThan(coolant.width));
    expect(rpm.width, speed.width);
    expect(speed.right, lessThan(rpm.left));
    expect(speed.center.dy, rpm.center.dy);
    expect(find.text('GEAR'), findsOneWidget);
    expect(
      tester.getRect(find.text('3')).height,
      greaterThan(tester.getRect(find.text('GEAR')).height * 4),
    );
    expect(find.text('60'), findsOneWidget);
    expect(find.text('3200'), findsOneWidget);
    expect(find.text('212'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
    expect(find.text('Off-road ABS'), findsOneWidget);
    expect(find.textContaining('FUEL:'), findsOneWidget);
    expect(find.textContaining('RANGE:'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.byType(TabletGauge), findsNWidgets(3));
    await tester.pumpWidget(const SizedBox());
    ble.dispose();
  });

  testWidgets('tablet shows unavailable speed with older firmware', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'tablet_layout': true,
      'unit_system': 'metric',
    });
    final ble = BleClient()
      ..status = BleStatus.connected
      ..telemetry = const Telemetry(coolantTempC: 100);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Dashboard(ble: ble),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('--'), findsOneWidget);
    expect(find.text('km/h'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    ble.dispose();
  });
}
