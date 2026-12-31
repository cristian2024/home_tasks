import 'package:flutter_test/flutter_test.dart';

/// Con el formulario de un objeto abierto, añade la propiedad [name] desde la
/// hoja «Añadir dato».
Future<void> addProperty(WidgetTester tester, String name) async {
  // Un campo recién escrito aún se está desplazando para mostrar su cursor.
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Añadir dato'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Añadir dato'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name).last);
  await tester.pumpAndSettle();
}
