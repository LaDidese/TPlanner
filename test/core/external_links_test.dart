import 'package:flutter_test/flutter_test.dart';

import 'package:tplanner/core/utils/external_links.dart';

void main() {
  test('windyUri punta al radar alla coordinata', () {
    expect(
      windyUri(35.0116, 135.7681).toString(),
      'https://www.windy.com/?radar,35.0116,135.7681,7',
    );
  });

  test('appleMapsDirectionsUri codifica spazi e virgole', () {
    final uri = appleMapsDirectionsUri('Fushimi Inari, Kyoto');
    expect(
      uri.toString(),
      'https://maps.apple.com/?daddr=Fushimi%20Inari%2C%20Kyoto',
    );
  });
}
