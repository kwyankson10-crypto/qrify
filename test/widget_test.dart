import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:qrify/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('payload builders', () {
    expect(buildPayload(QrKind.url, {'url': 'flutter.dev'}),
        'https://flutter.dev');
    expect(buildPayload(QrKind.wifi, {'ssid': 'Home;Net', 'password': 'p:w'}),
        r'WIFI:T:WPA;S:Home\;Net;P:p\:w;;');
    expect(buildPayload(QrKind.phone, {'phone': '+233 24 000 0000'}),
        'tel:+233240000000');
    expect(buildPayload(QrKind.email, {'email': 'a@b.co', 'subject': 'Hi there'}),
        'mailto:a@b.co?subject=Hi%20there');
  });

  testWidgets('generate and save a code', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const QrifyApp(skipSplash: true));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);

    await tester.enterText(find.byKey(const Key('field_url')), 'flutter.dev');
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final saved = await Store.load();
    expect(saved.single.data, 'https://flutter.dev');

    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();
    expect(find.text('flutter.dev'), findsWidgets);
  });
}
