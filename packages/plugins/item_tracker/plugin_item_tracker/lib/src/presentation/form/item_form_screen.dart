import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../common/item_tracker_l10n.dart';
import '../item_tracker_routes.dart';
import 'item_form_cubit.dart';

/// Crear o editar un objeto. Al guardar hace `pop` con el ID del objeto.
class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({super.key});

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _quantity = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _quantity.dispose();
    _unit.dispose();
    super.dispose();
  }

  void _syncInitialValues(ItemFormState state) {
    if (!_initialized && state.status != ItemFormStatus.loading) {
      _initialized = true;
      _name.text = state.name;
      _description.text = state.description;
      _quantity.text = '${state.quantity ?? ''}';
      _unit.text = state.unit;
    }
  }

  /// Desactivarlo con objetos dentro pregunta antes; al cancelar no cambia.
  Future<void> _setContainer(BuildContext context, ItemFormState state, bool value) async {
    final ItemTrackerTranslations$itemTracker$form$es formStrings = itemTrackerStrings.itemTracker.form;
    final ItemFormCubit cubit = context.read<ItemFormCubit>();
    final int count = state.contentsCount;
    if (value || count == 0) {
      cubit.setContainer(value);
      return;
    }
    final String? container = state.container?.name;
    final bool? takeOut = await showAppChoiceDialog<bool>(
      context,
      title: formStrings.containerOffTitle(name: state.name),
      message: container == null
          ? formStrings.containerOffMessageLoose(n: count)
          : formStrings.containerOffMessageParent(n: count, container: container),
      options: <AppDialogOption<bool>>[
        AppDialogOption<bool>(value: true, label: formStrings.containerOffConfirm),
      ],
    );
    if (takeOut ?? false) {
      cubit.setContainer(false, takeOutContents: true);
    }
  }

  /// Dice adónde fue el contenido que se sacó al guardar.
  void _announceTakenOut(BuildContext context, ItemFormState state) {
    final ItemTrackerTranslations$itemTracker$form$es formStrings = itemTrackerStrings.itemTracker.form;
    final int count = state.contentsCount;
    final String? container = state.container?.name;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            container == null
                ? formStrings.containerOffDoneLoose(n: count)
                : formStrings.containerOffDoneParent(n: count, container: container),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$form$es formStrings = itemTrackerStrings.itemTracker.form;
    final ItemFormCubit cubit = context.read<ItemFormCubit>();
    return BlocConsumer<ItemFormCubit, ItemFormState>(
      listener: (BuildContext context, ItemFormState state) {
        _syncInitialValues(state);
        if (state.status == ItemFormStatus.saved) {
          if (state.takeOutContents) {
            _announceTakenOut(context, state);
          }
          context.pop(state.savedItemId);
        }
      },
      builder: (BuildContext context, ItemFormState state) {
        _syncInitialValues(state);
        final ItemFormError? error = state.error;
        String? fieldError(ValidationField field) =>
            error is ItemFormValidationError && error.error.field == field ? validationMessage(error.error) : null;

        return Scaffold(
          appBar: AppTopBar(title: Text(cubit.isEditing ? formStrings.editTitle : formStrings.createTitle)),
          body: state.status == ItemFormStatus.loading
              ? const AppLoadingView()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Form(
                        key: _form,
                        // Una columna y no un ListView: el Form valida solo los
                        // campos construidos, y así lo están todos.
                        child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (state.initialIdentifier case final ({String rawValue, IdentifierType type}) identifier?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: AppNote(
                          icon: AppIcons.link,
                          text: formStrings.initialIdentifier(
                            type: identifierTypeLabel(identifier.type),
                            value: identifier.rawValue,
                          ),
                        ),
                      ),
                    if (state.parentPath.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: AppNote(icon: AppIcons.box, text: formStrings.parent(path: formatItemPath(state.parentPath))),
                      ),
                    if (error is ItemFormGeneralError)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: Text(
                          errorMessage(error.error),
                          style: TextStyle(color: Theme.of(context).colorScheme.error),
                        ),
                      ),
                    AppTextField(
                      label: formStrings.name,
                      controller: _name,
                      maxLength: ItemValidator.maxNameLength,
                      textInputAction: TextInputAction.next,
                      errorText: fieldError(ValidationField.name),
                      validator: (String? value) => validateWith(value, ItemValidator.name),
                      onChanged: (String _) => cubit.edited(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      label: formStrings.description,
                      controller: _description,
                      maxLines: 4,
                      maxLength: ItemValidator.maxDescriptionLength,
                      errorText: fieldError(ValidationField.description),
                      validator: (String? value) => validateWith(value, ItemValidator.description),
                      onChanged: (String _) => cubit.edited(),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _FieldPair(
                      first: AppTextField(
                        label: formStrings.quantity,
                        controller: _quantity,
                        hint: formStrings.quantityHint,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        errorText: fieldError(ValidationField.quantity),
                        validator: (String? value) => validateWith(value, ItemValidator.parseQuantity),
                        onChanged: (String _) => cubit.edited(),
                      ),
                      second: AppTextField(
                        label: formStrings.unit,
                        controller: _unit,
                        hint: formStrings.unitHint,
                        maxLength: ItemValidator.maxUnitLength,
                        textInputAction: TextInputAction.done,
                        errorText: fieldError(ValidationField.unit),
                        validator: (String? value) => validateWith(value, ItemValidator.unit),
                        onChanged: (String _) => cubit.edited(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: AppSwitchTile(
                        title: formStrings.container,
                        subtitle: formStrings.containerHelp,
                        value: state.isContainer,
                        onChanged: (bool value) => _setContainer(context, state, value),
                      ),
                    ),
                    if (cubit.itemId case final String itemId?) ...<Widget>[
                      AppSectionHeader(
                        formStrings.identifiers,
                        trailing: AppButton(
                          label: formStrings.addIdentifier,
                          icon: AppIcons.link,
                          variant: AppButtonVariant.text,
                          onPressed: () => context.push<String>(ItemTrackerRoutes.addIdentifier(itemId)),
                        ),
                      ),
                      Text(formStrings.identifiersHelp, style: Theme.of(context).textTheme.bodySmall),
                    ],
                    AppSectionHeader(
                      formStrings.metadata,
                      trailing: AppButton(
                        label: formStrings.addField,
                        icon: AppIcons.plus,
                        variant: AppButtonVariant.text,
                        onPressed: cubit.addEntry,
                      ),
                    ),
                    if (error is ItemFormValidationError &&
                        error.error.field == ValidationField.metadata &&
                        error.entryId == null)
                      Text(
                        validationMessage(error.error),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    for (final MetadataEntry entry in state.entries)
                      _MetadataRow(
                        key: ValueKey<int>(entry.id),
                        entry: entry,
                        error: error != null && error is! ItemFormGeneralError ? _entryError(error, entry) : null,
                      ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      formStrings.metadataHelp,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppThemeColors.of(context).textSecondary),
                    ),
                  ],
                  ),
                        ),
                      ),
                    ),
                    AppFooterActions(
                      children: <Widget>[
                        AppButton(
                          label: formStrings.save,
                          expand: true,
                          isLoading: state.status == ItemFormStatus.submitting,
                          onPressed: () {
                            if (_form.currentState?.validate() ?? false) {
                              cubit.submit(
                                name: _name.text,
                                description: _description.text,
                                quantity: _quantity.text,
                                unit: _unit.text,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }

  String? _entryError(ItemFormError error, MetadataEntry entry) => switch (error) {
        ItemFormDuplicatedKey(:final int entryId) ||
        ItemFormInvalidNumber(:final int entryId) ||
        ItemFormValidationError(entryId: final int entryId) when entryId == entry.id =>
          entryErrorText(error),
        _ => null,
      };
}

/// Dos campos cortos en la misma línea. Con texto grande, uno debajo del otro:
/// en media pantalla se partirían las palabras de sus etiquetas.
class _FieldPair extends StatelessWidget {
  const _FieldPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  static const double _maxScaleSideBySide = 1.3;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > _maxScaleSideBySide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[first, const SizedBox(height: AppSpacing.md), second],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: first),
        const SizedBox(width: AppSpacing.s300),
        Expanded(child: second),
      ],
    );
  }
}

/// Texto de un error de una fila de datos adicionales.
String? entryErrorText(ItemFormError? error) {
  final ItemTrackerTranslations$itemTracker$errors$es errors = itemTrackerStrings.itemTracker.errors;
  return switch (error) {
    ItemFormDuplicatedKey(:final String key) => errors.metadataKeyDuplicated(key: key),
    ItemFormInvalidNumber() => errors.numberInvalid,
    ItemFormValidationError(:final ItemValidationException error) => validationMessage(error),
    ItemFormGeneralError() || null => null,
  };
}

class _MetadataRow extends StatefulWidget {
  const _MetadataRow({super.key, required this.entry, required this.error});

  final MetadataEntry entry;
  final String? error;

  @override
  State<_MetadataRow> createState() => _MetadataRowState();
}

class _MetadataRowState extends State<_MetadataRow> {
  late final TextEditingController _key = TextEditingController(text: widget.entry.key);
  late final TextEditingController _value = TextEditingController(text: widget.entry.text);
  final GlobalKey<AppTextFieldState> _keyField = GlobalKey<AppTextFieldState>();
  final GlobalKey<AppTextFieldState> _valueField = GlobalKey<AppTextFieldState>();

  /// La fila con [key] o [text] tal como está en el campo, que puede ir por
  /// delante del estado del cubit.
  MetadataEntry _current({String? key, String? text}) =>
      widget.entry.copyWith(key: key ?? _key.text, text: text ?? _value.text);

  /// Si cambian las demás filas o el tipo de esta, la clave puede pasar a
  /// estar repetida o el valor a no ser un número: se revalida lo tocado.
  void _onEntriesChanged(BuildContext context, ItemFormState state) {
    _keyField.currentState?.revalidate();
    _valueField.currentState?.revalidate();
  }

  @override
  void dispose() {
    _key.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$form$es formStrings = itemTrackerStrings.itemTracker.form;
    final ItemFormCubit cubit = context.read<ItemFormCubit>();
    final MetadataEntry entry = widget.entry;
    final Widget valueField = entry.type == MetadataValueType.boolean
        ? SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(formStrings.value),
            value: entry.flag,
            onChanged: (bool flag) => cubit.updateEntry(entry.copyWith(flag: flag)),
          )
        : AppTextField(
            key: _valueField,
            label: formStrings.value,
            controller: _value,
            validator: (String? text) => entryErrorText(ItemFormCubit.valueError(_current(text: text ?? ''))),
            keyboardType: entry.type == MetadataValueType.number
                ? const TextInputType.numberWithOptions(decimal: true, signed: true)
                : TextInputType.text,
            onChanged: (String text) => cubit.updateEntry(entry.copyWith(text: text)),
          );
    return BlocListener<ItemFormCubit, ItemFormState>(
      listenWhen: (ItemFormState previous, ItemFormState current) => previous.entries != current.entries,
      listener: _onEntriesChanged,
      child: Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s300),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.s300,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: AppSpacing.xs,
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: _keyField,
                    label: formStrings.key,
                    controller: _key,
                    errorText: widget.error,
                    validator: (String? key) => entryErrorText(
                      ItemFormCubit.keyError(_current(key: key ?? ''), context.read<ItemFormCubit>().state.entries),
                    ),
                    onChanged: (String key) => cubit.updateEntry(entry.copyWith(key: key)),
                  ),
                ),
                AppIconButton(
                  icon: AppIcons.trash2,
                  tooltip: formStrings.removeField(key: entry.key.isEmpty ? '' : entry.key),
                  onPressed: () => cubit.removeEntry(entry.id),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: <Widget>[
                Expanded(child: _TypeField(entry: entry)),
                Expanded(child: valueField),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// Elegir el tipo de un dato adicional, con su etiqueta encima como un campo.
class _TypeField extends StatelessWidget {
  const _TypeField({required this.entry});

  final MetadataEntry entry;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$form$es formStrings = itemTrackerStrings.itemTracker.form;
    final ThemeData theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s150,
      children: <Widget>[
        ExcludeSemantics(
          child: Text(formStrings.valueType, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurface)),
        ),
        Semantics(
          label: formStrings.valueType,
          child: DropdownMenu<MetadataValueType>(
            initialSelection: entry.type,
            expandedInsets: EdgeInsets.zero,
            trailingIcon: const Icon(AppIcons.chevronDown),
            selectedTrailingIcon: const Icon(AppIcons.chevronDown),
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.s300),
              constraints: const BoxConstraints.tightFor(height: AppSizes.controlLarge),
            ),
            dropdownMenuEntries: <DropdownMenuEntry<MetadataValueType>>[
              DropdownMenuEntry<MetadataValueType>(value: MetadataValueType.text, label: formStrings.typeText),
              DropdownMenuEntry<MetadataValueType>(value: MetadataValueType.number, label: formStrings.typeNumber),
              DropdownMenuEntry<MetadataValueType>(value: MetadataValueType.boolean, label: formStrings.typeBoolean),
            ],
            onSelected: (MetadataValueType? type) =>
                context.read<ItemFormCubit>().updateEntry(entry.copyWith(type: type)),
          ),
        ),
      ],
    );
  }
}
