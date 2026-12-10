import 'package:flutter_test/flutter_test.dart';
import 'package:tplanner/core/map/app_map.dart';

void main() {
  test('la longitudine fuori range torna in [-180, 180)', () {
    expect(normalizeLongitude(190), -170);
    expect(normalizeLongitude(-190), 170);
    expect(normalizeLongitude(180), -180);
    expect(normalizeLongitude(-180), -180);
    expect(normalizeLongitude(540), -180);
    expect(normalizeLongitude(12.5), 12.5);
    expect(normalizeLongitude(0), 0);
  });
}
