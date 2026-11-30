import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:soft_vault/metadata_actor_image.dart';

class _NetworkHttpOverrides extends HttpOverrides {}

// Opt in with --dart-define=ACTOR_IMAGE_TEST_URL=<public HTTPS image>.
// Keep ordinary tests independent of external services and network access.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('image hosts must resolve exclusively to public unicast addresses', () {
    for (final address in [
      '198.18.0.1',
      '192.0.2.1',
      '2001:db8::1',
      '2002::1',
      '::1',
      '3fff::1',
    ]) {
      expect(
        isPublicImageAddress(InternetAddress(address)),
        isFalse,
        reason: address,
      );
    }
    for (final address in ['1.1.1.1', '2606:4700:4700::1111']) {
      expect(
        isPublicImageAddress(InternetAddress(address)),
        isTrue,
        reason: address,
      );
    }
  });
  const url = String.fromEnvironment('ACTOR_IMAGE_TEST_URL');
  test(
    'public HTTPS image downloads over TLS and decodes for metadata import',
    () async {
      final bytes = await HttpOverrides.runWithHttpOverrides(
        () => downloadActorImage(url),
        _NetworkHttpOverrides(),
      );
      expect(bytes, isNotEmpty);
      final png = await validateActorImage(bytes);
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    },
    skip: url.isEmpty
        ? 'Set ACTOR_IMAGE_TEST_URL to run the live TLS check.'
        : false,
    timeout: const Timeout(Duration(seconds: 40)),
  );
}
