import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_701/main_demo.dart';
import 'package:mobile_701/tablet_gauge.dart';

void main() {
  test('demo sweep reaches every coolant zone and the RPM redline', () {
    final samples = [
      for (var s = 0; s <= 60; s++) demoTelemetry(Duration(seconds: s)),
    ];
    expect(
      samples.map((t) => coolantGaugeColor(t.tempFahrenheit)).toSet(),
      {coolantBlue, coolantGreen, coolantYellow, coolantRed},
    );
    expect(samples.any((t) => t.rpm >= 9000), isTrue);
    expect(samples.any((t) => t.speedKmh! > 190), isTrue);
  });

  test('demo shows neutral for a few seconds, then gears 1 to 6', () {
    // The speed sweep rises for the first 22 seconds.
    final gears = [
      for (var s = 0; s <= 22; s++) demoTelemetry(Duration(seconds: s)).gear,
    ];
    expect(gears.where((g) => g == 0).length, greaterThanOrEqualTo(3));
    expect(gears.toSet().toList(), [0, 1, 2, 3, 4, 5, 6]);
  });
}
