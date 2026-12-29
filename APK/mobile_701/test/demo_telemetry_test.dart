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
}
