import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ludo/main.dart';

import 'helpers.dart';

Finder field(String key) {
  return find.descendant(
    of: find.byKey(Key(key)),
    matching: find.byType(EditableText),
  );
}

Future<void> openHome(WidgetTester tester, Size size) async {
  useScreen(tester, size);
  await tester.pumpWidget(const LudoApp());
  await tester.pumpAndSettle();
}

Future<void> press(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pump();
}

void main() {
  setUpAll(loadFredoka);

  testWidgets('kode room yang salah menampilkan pesan', (tester) async {
    await openHome(tester, const Size(390, 844));
    await tester.enterText(field('nama'), 'Raka');
    await tester.enterText(field('kode'), 'ABC');
    await tester.pump();
    await press(tester, 'Gabung');
    expect(
      find.text('Kode room-nya salah. Cek lagi huruf dan angkanya.'),
      findsOneWidget,
    );
  });

  testWidgets('isian kosong diingatkan', (tester) async {
    await openHome(tester, const Size(390, 844));
    await press(tester, 'Buat room');
    expect(find.text('Isi nama kamu dulu.'), findsOneWidget);

    await tester.enterText(field('nama'), 'Raka');
    await tester.pump();
    expect(find.text('Isi nama kamu dulu.'), findsNothing);

    await press(tester, 'Gabung');
    expect(find.text('Isi kode room dari temanmu dulu.'), findsOneWidget);
  });

  testWidgets('layar masuk muat di HP kecil dan besar', (tester) async {
    for (final size in phoneSizes) {
      await openHome(tester, size);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Gabung'));
      await tester.pumpAndSettle();
      expect(find.text('Gabung').hitTestable(), findsOneWidget);
    }
  });
}
