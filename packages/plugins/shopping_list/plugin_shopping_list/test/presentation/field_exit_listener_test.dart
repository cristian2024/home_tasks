import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_shopping_list/src/presentation/common/field_exit_listener.dart';

void main() {
  testWidgets('avisa al salir del campo sin añadir un destino de foco vacío', (WidgetTester tester) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    int exits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              FieldExitListener(
                onExit: () => exits++,
                child: const TextField(decoration: InputDecoration(labelText: 'Nombre')),
              ),
              const TextField(decoration: InputDecoration(labelText: 'Otro')),
            ],
          ),
        ),
      ),
    );

    // Un destino del lector sin nada que leer: lo crea un `Focus` que puede
    // recibir el foco alrededor del campo.
    final SemanticsFinder unlabeledFocusable = find.semantics.byPredicate((SemanticsNode node) {
      final SemanticsData data = node.getSemanticsData();
      return data.hasAction(SemanticsAction.focus) &&
          data.label.isEmpty &&
          data.tooltip.isEmpty &&
          data.value.isEmpty;
    });
    expect(unlabeledFocusable, findsNothing);

    final FocusNode field = tester.widget<EditableText>(find.byType(EditableText).first).focusNode;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(field.hasPrimaryFocus, isTrue);
    expect(exits, 0);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(field.hasFocus, isFalse);
    expect(exits, 1);
    semantics.dispose();
  });
}
