/// Demo entry point with simulated telemetry, for emulators without a display:
/// flutter run -t lib/main_demo.dart
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ble_client.dart';
import 'main.dart' as app;
import 'telemetry.dart';

@pragma('vm:entry-point')
void overlayMain() => app.overlayMain();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await app.configureSystemUi();
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('tablet_layout', true);
  await prefs.setBool('keep_display_on', true);
  runApp(app.Mobile701App(ble: DemoBleClient()..start()));
}

/// Goes from 0 to 1 and back once per [period].
double _sweep(Duration elapsed, Duration period) {
  final phase =
      (elapsed.inMilliseconds % period.inMilliseconds) / period.inMilliseconds;
  return 1 - (2 * phase - 1).abs();
}

Telemetry demoTelemetry(
  Duration elapsed, {
  double fuelLiters = 8,
  bool offroadAbsRequested = false,
}) {
  // Full ranges of the tablet gauges: 80-280 °F, 0-10000 rpm, 0-120 mph.
  final coolantF = 80 + 200 * _sweep(elapsed, const Duration(seconds: 60));
  final rpm = 10000 * _sweep(elapsed, const Duration(seconds: 30));
  final speedKmh = 193.1 * _sweep(elapsed, const Duration(seconds: 44));
  return Telemetry(
    rpm: rpm.round(),
    coolantTempC: ((coolantF - 32) * 5 / 9).round(),
    // Equal speed bands for N (0) then 1-6, so neutral stays readable.
    gear: (speedKmh / (193.1 / 7)).floor().clamp(0, 6),
    canActive: true,
    sideStand: 2,
    fuelLiters: fuelLiters,
    fuelPercent: (fuelLiters / Telemetry.tankCapacityLiters * 100).round(),
    mpg: 48.5,
    offroadAbsRequested: offroadAbsRequested,
    speedKmh: speedKmh,
  );
}

class DemoBleClient extends BleClient {
  final _clock = Stopwatch();
  Timer? _timer;
  double _fuelLiters = 8;
  bool _offroadAbs = false;

  @override
  Future<void> start() async {
    status = BleStatus.connected;
    protocolVersion = Telemetry.protocolVersion;
    _clock.start();
    _timer ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _update(),
    );
    _update();
  }

  void _update() {
    telemetry = demoTelemetry(
      _clock.elapsed,
      fuelLiters: _fuelLiters,
      offroadAbsRequested: _offroadAbs,
    );
    notifyListeners();
  }

  @override
  Future<void> resetFuel() async {
    _fuelLiters = Telemetry.tankCapacityLiters;
    _update();
  }

  @override
  Future<void> addFuel(double liters) async {
    _fuelLiters = (_fuelLiters + liters).clamp(
      0,
      Telemetry.tankCapacityLiters,
    );
    _update();
  }

  @override
  Future<void> setOffroadAbs(bool enabled) async {
    _offroadAbs = enabled;
    _update();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
