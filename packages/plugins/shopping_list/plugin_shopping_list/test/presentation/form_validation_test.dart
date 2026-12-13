import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_shopping_list/plugin_shopping_list.dart';
import 'package:plugin_shopping_list/src/presentation/form/shopping_item_form_cubit.dart';
import 'package:plugin_shopping_list/src/presentation/list/shopping_list_cubit.dart';

import '../helpers/presentation_fixtures.dart';

/// Validación mientras se escribe: un campo sin tocar no muestra error; desde
/// que se pulsa Guardar o se deja, se revalida con cada cambio.
void main() {
  late PluginHarness harness;

  setUp(() async {
    harness = PluginHarness();
    await harness.initialize();
  });
  tearDown(() => harness.dispose());

  group('ShoppingItemFormCubit', () {
    Future<ShoppingItemFormCubit> create() async {
      final ShoppingListDependencies deps = harness.deps;
      final ShoppingItemFormCubit cubit = ShoppingItemFormCubit(
        itemId: null,
        getItem: deps.getItem,
        watchCategories: deps.watchCategories,
        createItem: deps.createItem,
        updateItem: deps.updateItem,
        deleteItems: deps.deleteItems,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      return cubit;
    }

    const ShoppingItemFormError nameEmpty = ShoppingItemFormValidationError(
      ShoppingValidationException(ShoppingValidationField.name, ShoppingValidationReason.empty),
    );

    test('un campo sin tocar no muestra error al escribir', () async {
      final ShoppingItemFormCubit cubit = await create();
      cubit
        ..fieldChanged(ShoppingItemFormField.name, 'H')
        ..fieldChanged(ShoppingItemFormField.name, '')
        ..setRecurrenceMode(RecurrenceMode.fixed)
        ..fieldChanged(ShoppingItemFormField.everyDays, '0');

      expect(cubit.state.fieldErrors, isEmpty);
    });

    test('tras Guardar, corregir el campo quita el error sin pulsar nada', () async {
      final ShoppingItemFormCubit cubit = await create();
      await cubit.submit();
      expect(cubit.state.fieldErrors, <ShoppingItemFormField, ShoppingItemFormError>{
        ShoppingItemFormField.name: nameEmpty,
      });

      cubit.fieldChanged(ShoppingItemFormField.name, 'Huevos');
      expect(cubit.state.fieldErrors, isEmpty);

      cubit.fieldChanged(ShoppingItemFormField.name, ' ');
      expect(cubit.state.fieldErrors[ShoppingItemFormField.name], nameEmpty);
      expect(await harness.repository.getItems(), isEmpty);
    });

    test('al dejar un campo se valida desde ese momento', () async {
      final ShoppingItemFormCubit cubit = await create();
      cubit
        ..setRecurrenceMode(RecurrenceMode.fixed)
        ..fieldChanged(ShoppingItemFormField.everyDays, '0')
        ..fieldLeft(ShoppingItemFormField.everyDays);
      expect(cubit.state.fieldErrors[ShoppingItemFormField.everyDays], const ShoppingItemFormInvalidDays());

      cubit.fieldChanged(ShoppingItemFormField.everyDays, '7');
      expect(cubit.state.fieldErrors, isEmpty);
    });

    test('el rango sale cuando se tocaron los dos días y se va al corregirlo', () async {
      final ShoppingItemFormCubit cubit = await create();
      cubit
        ..fieldChanged(ShoppingItemFormField.name, 'Huevos')
        ..setRecurrenceMode(RecurrenceMode.range)
        ..fieldChanged(ShoppingItemFormField.minDays, '9')
        ..fieldLeft(ShoppingItemFormField.minDays)
        ..fieldChanged(ShoppingItemFormField.maxDays, '1');
      expect(cubit.state.fieldErrors, isEmpty);

      cubit.fieldLeft(ShoppingItemFormField.maxDays);
      expect(cubit.state.fieldErrors[ShoppingItemFormField.minDays], const ShoppingItemFormInvalidRange());

      cubit.fieldChanged(ShoppingItemFormField.maxDays, '15');
      expect(cubit.state.fieldErrors, isEmpty);
      await cubit.submit();
      expect((await harness.repository.getItems()).single.recurrence, Recurrence.between(9, 15));
    });

    test('un modo de recurrencia elegido tras Guardar empieza sin error', () async {
      final ShoppingItemFormCubit cubit = await create();
      await cubit.submit();
      cubit
        ..fieldChanged(ShoppingItemFormField.name, 'Huevos')
        ..setRecurrenceMode(RecurrenceMode.fixed);

      expect(cubit.state.fieldErrors, isEmpty);
    });

    test('un error general se quita al editar', () async {
      final ShoppingListDependencies deps = harness.deps;
      final ShoppingItemFormCubit cubit = ShoppingItemFormCubit(
        itemId: 'missing',
        getItem: deps.getItem,
        watchCategories: deps.watchCategories,
        createItem: deps.createItem,
        updateItem: deps.updateItem,
        deleteItems: deps.deleteItems,
      );
      addTearDown(cubit.close);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.error, isNotNull);

      cubit.fieldChanged(ShoppingItemFormField.name, 'Huevos');
      expect(cubit.state.error, isNull);
    });
  });

  group('crear desde la lista', () {
    Future<ShoppingListCubit> open() async {
      final ShoppingListDependencies deps = harness.deps;
      final ShoppingListCubit cubit = ShoppingListCubit(
        watchList: deps.watchList,
        markPurchased: deps.markPurchased,
        undoPurchase: deps.undoPurchase,
        markPending: deps.markPending,
        revertItem: deps.revertItem,
        clearPurchased: deps.clearPurchased,
        createItem: deps.createItem,
        deleteItems: deps.deleteItems,
        restoreItem: deps.restoreItem,
        preferences: deps.preferences,
      );
      addTearDown(cubit.close);
      await cubit.openQuickAdd();
      return cubit;
    }

    test('sin tocar no muestra error; salir vacío tampoco', () async {
      final ShoppingListCubit cubit = await open();
      cubit
        ..quickAddChanged('P')
        ..quickAddChanged('')
        ..quickAddLeft();

      expect(cubit.state.quickAdd?.error, isNull);
    });

    test('tras crear sin nombre, escribirlo quita el error sin pulsar nada', () async {
      final ShoppingListCubit cubit = await open();
      expect(await cubit.submitQuickAdd(''), isFalse);
      expect(cubit.state.quickAdd?.error, const QuickAddEmpty());

      cubit.quickAddChanged('Pan');
      expect(cubit.state.quickAdd?.error, isNull);

      expect(await cubit.submitQuickAdd('Pan'), isTrue);
      expect(cubit.state.quickAdd, const QuickAddState());
    });

    test('al salir con un nombre demasiado largo muestra el error', () async {
      final ShoppingListCubit cubit = await open();
      final String long = 'a' * (ShoppingValidator.maxNameLength + 1);
      cubit.quickAddChanged(long);
      expect(cubit.state.quickAdd?.error, isNull);

      cubit.quickAddLeft();
      expect(cubit.state.quickAdd?.error, QuickAddTooLong(long.length));
    });
  });
}
