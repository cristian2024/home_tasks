import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/create_item.dart';
import '../../i18n/strings.g.dart';
import '../code/item_code.dart';
import '../common/add_identifier.dart';
import '../common/announce.dart';
import '../common/item_tracker_l10n.dart';
import '../common/property_l10n.dart';
import '../item_tracker_routes.dart';
import 'field_row.dart';
import 'item_form_cubit.dart';
import 'property_card.dart';
import 'property_entry.dart';

/// Crear o editar un objeto. Al guardar hace `pop` con el ID del objeto.
class ItemFormScreen extends StatefulWidget {
  const ItemFormScreen({super.key, required this.today});

  /// El día de hoy, para elegir la fecha de compra.
  final DateTime Function() today;

  @override
  State<ItemFormScreen> createState() => _ItemFormScreenState();
}

class _ItemFormScreenState extends State<ItemFormScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _description = TextEditingController();
  final TextEditingController _quantity = TextEditingController();
  final TextEditingController _unit = TextEditingController();
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final Map<int, GlobalKey<PropertyCardState>> _cardKeys = <int, GlobalKey<PropertyCardState>>{};

  /// Agrupa «Añadir dato» con su sección, para poder llevarle el foco.
  final FocusNode _addPropertyGroup = FocusNode(canRequestFocus: false, skipTraversal: true);
  bool _initialized = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _quantity.dispose();
    _unit.dispose();
    _addPropertyGroup.dispose();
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

  Future<void> _pickIdentifiers(ItemFormCubit cubit, String location) async {
    final List<IdentifierInput>? picked = await context.push<List<IdentifierInput>>(location);
    if (picked != null && !cubit.isClosed) {
      cubit.addIdentifiers(picked);
    }
  }

  Future<void> _addProperty(ItemFormCubit cubit) async {
    final ItemTrackerTranslations$itemTracker$properties$es strings = itemTrackerStrings.itemTracker.properties;
    // Al cerrarse, la hoja devuelve el foco a quien lo tenía. Si era un campo,
    // lo siguiente que se escribiera acabaría en él.
    _addPropertyGroup.traversalDescendants.firstOrNull?.requestFocus();
    final PropertyKind? kind = await showAppActionSheet<PropertyKind>(
      context,
      label: strings.add,
      showLabel: true,
      actions: <AppSheetAction<PropertyKind>>[
        for (final PropertyKind kind in cubit.state.availableKinds)
          AppSheetAction<PropertyKind>(
            value: kind,
            label: propertyKindName(kind),
            icon: switch (kind) {
              PropertyKind.size => AppIcons.maximize2,
              PropertyKind.dimensions => AppIcons.ruler,
              PropertyKind.capacity => AppIcons.beaker,
              PropertyKind.color => AppIcons.palette,
              PropertyKind.purchaseDate => AppIcons.calendar,
              PropertyKind.custom => AppIcons.pencil,
            },
            subtitle: switch (kind) {
              PropertyKind.dimensions => strings.dimensionsHelp,
              PropertyKind.capacity => strings.capacityHelp,
              PropertyKind.custom => strings.customHelp,
              _ => null,
            },
          ),
      ],
    );
    if (kind == null || !mounted) {
      return;
    }
    final int entryId = cubit.addProperty(kind);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? card = _cardKeys[entryId]?.currentContext;
      if (card != null) {
        unawaited(Scrollable.ensureVisible(card, alignment: 0.5));
      }
    });
  }

  /// Quita la tarjeta, lo anuncia y pasa el foco a la siguiente o, si era la
  /// última, a «Añadir dato».
  void _removeProperty(ItemFormCubit cubit, PropertyEntry entry) {
    final List<PropertyEntry> properties = cubit.state.properties;
    final PropertyEntry? next = properties.skipWhile((PropertyEntry other) => other.id != entry.id).skip(1).firstOrNull;
    final String name = entry.name;
    cubit.removeProperty(entry.id);
    _cardKeys.remove(entry.id);
    announce(
      context,
      itemTrackerStrings.itemTracker.properties.removed(property: name.isEmpty ? propertyKindName(entry.kind) : name),
    );
    if (next == null) {
      _addPropertyGroup.traversalDescendants.firstOrNull?.requestFocus();
    } else {
      _cardKeys[next.id]?.currentState?.focus();
    }
  }

  /// Valida todos los campos y lleva el foco al primero con error.
  bool _validate() {
    final Set<FormFieldState<Object?>> invalid = _form.currentState?.validateGranularly() ?? <FormFieldState<Object?>>{};
    double topOf(AppTextFieldState field) => (field.context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero).dy;
    (invalid.whereType<AppTextFieldState>().toList()
          ..sort((AppTextFieldState a, AppTextFieldState b) => topOf(a).compareTo(topOf(b))))
        .firstOrNull
        ?.focus();
    return invalid.isEmpty;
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
    final ItemTrackerTranslations$itemTracker$properties$es propertyStrings = itemTrackerStrings.itemTracker.properties;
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
                    FieldRow(
                      children: <Widget>[
                        AppTextField(
                          label: formStrings.quantity,
                          controller: _quantity,
                          hint: formStrings.quantityHint,
                          keyboardType: TextInputType.number,
                          textInputAction: TextInputAction.next,
                          errorText: fieldError(ValidationField.quantity),
                          validator: (String? value) => validateWith(value, ItemValidator.parseQuantity),
                          onChanged: (String _) => cubit.edited(),
                        ),
                        AppTextField(
                          label: formStrings.unit,
                          controller: _unit,
                          hint: formStrings.unitHint,
                          maxLength: ItemValidator.maxUnitLength,
                          textInputAction: TextInputAction.done,
                          errorText: fieldError(ValidationField.unit),
                          validator: (String? value) => validateWith(value, ItemValidator.unit),
                          onChanged: (String _) => cubit.edited(),
                        ),
                      ],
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
                          onPressed: () => unawaited(addIdentifier(context, itemId: itemId, itemName: _name.text.trim())),
                        ),
                      ),
                      Text(formStrings.identifiersHelp, style: Theme.of(context).textTheme.bodySmall),
                    ] else
                      _NewIdentifiers(
                        identifiers: state.identifiers,
                        onScan: () => unawaited(_pickIdentifiers(cubit, ItemTrackerRoutes.pickScanned)),
                        onGenerate: () => unawaited(
                          _pickIdentifiers(cubit, ItemTrackerRoutes.pickGenerated(name: _name.text.trim())),
                        ),
                        onRemove: cubit.removeIdentifier,
                      ),
                    Focus(
                      focusNode: _addPropertyGroup,
                      includeSemantics: false,
                      child: AppSectionHeader(
                        propertyStrings.title,
                        trailing: AppButton(
                          label: propertyStrings.add,
                          icon: AppIcons.plus,
                          variant: AppButtonVariant.text,
                          onPressed: state.canAddProperty ? () => unawaited(_addProperty(cubit)) : null,
                        ),
                      ),
                    ),
                    if (error is ItemFormValidationError && error.error.field == ValidationField.properties)
                      Text(
                        validationMessage(error.error),
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    if (state.properties.isEmpty)
                      Text(
                        propertyStrings.emptyHint,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppThemeColors.of(context).textSecondary),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.md,
                        children: <Widget>[
                          for (final PropertyEntry entry in state.properties)
                            PropertyCard(
                              key: _cardKeys.putIfAbsent(entry.id, GlobalKey<PropertyCardState>.new),
                              entry: entry,
                              today: widget.today,
                              onRemove: () => _removeProperty(cubit, entry),
                            ),
                        ],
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
                            if (_validate()) {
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
}

/// Los identificadores que tendrá un objeto nuevo, y cómo añadirlos: se
/// escanean o se generan. Se asocian al guardar el objeto.
class _NewIdentifiers extends StatelessWidget {
  const _NewIdentifiers({
    required this.identifiers,
    required this.onScan,
    required this.onGenerate,
    required this.onRemove,
  });

  final List<IdentifierInput> identifiers;
  final VoidCallback onScan;
  final VoidCallback onGenerate;
  final ValueChanged<IdentifierInput> onRemove;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$identifier$es strings = itemTrackerStrings.itemTracker.identifier;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(strings.section),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              for (final IdentifierInput identifier in identifiers) ...<Widget>[
                _NewIdentifierTile(identifier: identifier, onRemove: () => onRemove(identifier)),
                const Divider(height: AppSizes.strokeThin),
              ],
              AppSettingsTile(icon: AppIcons.scanLine, title: strings.scan, subtitle: strings.scanHelp, onTap: onScan),
              const Divider(height: AppSizes.strokeThin),
              AppSettingsTile(
                icon: AppIcons.qrCode,
                title: strings.generate,
                subtitle: strings.generateHelpForm,
                onTap: onGenerate,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NewIdentifierTile extends StatelessWidget {
  const _NewIdentifierTile({required this.identifier, required this.onRemove});

  final IdentifierInput identifier;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final String type = identifierTypeLabel(identifier.type);
    final String value = formatIdentifierValue(identifier.rawValue);
    return AppSettingsTile(
      icon: identifierTypeIcon(identifier.type),
      title: type,
      subtitle: value,
      trailing: AppIconButton(
        icon: AppIcons.unlink,
        tooltip: itemTrackerStrings.itemTracker.identifier.remove(type: type, value: value),
        variant: AppIconButtonVariant.subtle,
        onPressed: onRemove,
      ),
    );
  }
}
