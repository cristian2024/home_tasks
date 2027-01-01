import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/presentation_fixtures.dart';

void main() {
  late PluginHarness harness;

  setUp(() => harness = PluginHarness());
  tearDown(() => harness.dispose());

  testWidgets('la lectura abre el objeto aunque el sistema no confirme el '
      'aviso, como iOS con VoiceOver', (WidgetTester tester) async {
    final List<Object?> announcements = <Object?>[];
    final TestDefaultBinaryMessenger messenger =
        tester.binding.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (Object? message) {
        announcements.add(message);
        return Completer<Object?>().future;
      },
    );
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        null,
      ),
    );
    await harness.createItem('Caja A', qr: 'QR-123');
    await harness.pump(tester);
    await tester.tap(find.text('Escanear'));
    await tester.pumpAndSettle();

    harness.hardware.camera.emit('QR-123');
    await tester.pumpAndSettle();

    expect(announcements, isNotEmpty);
    expect(find.text('Caja A'), findsWidgets);
  });
}
