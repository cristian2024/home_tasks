import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../common/property_l10n.dart';
import 'field_row.dart';
import 'item_form_cubit.dart';
import 'property_entry.dart';

ItemTrackerTranslations$itemTracker$properties$es get _strings => itemTrackerStrings.itemTracker.properties;

/// Tarjeta para editar una propiedad del formulario de un objeto.
class PropertyCard extends StatefulWidget {
  const PropertyCard({super.key, required this.entry, required this.today, required this.onRemove});

  final PropertyEntry entry;

  /// El día de hoy, para elegir la fecha de compra.
  final DateTime Function() today;
  final VoidCallback onRemove;

  @override
  State<PropertyCard> createState() => PropertyCardState();
}

class PropertyCardState extends State<PropertyCard> {
  /// Agrupa los controles de la tarjeta; él mismo no recibe el foco.
  final FocusNode _group = FocusNode(canRequestFocus: false, skipTraversal: true);

  PropertyEntry get _entry => widget.entry;

  /// Lleva el foco al primer control de la tarjeta.
  void focus() => _group.traversalDescendants.firstOrNull?.requestFocus();

  @override
  void dispose() {
    _group.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final PropertyKind kind = _entry.kind;
    final String name = propertyKindName(kind);
    final String customName = _entry.name;
    return Focus(
      focusNode: _group,
      includeSemantics: false,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.xs, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.s300,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(child: Text(name, style: Theme.of(context).textTheme.labelLarge)),
                AppIconButton(
                  icon: AppIcons.trash,
                  tooltip: _strings.remove(property: customName.isEmpty ? name : customName),
                  variant: AppIconButtonVariant.subtle,
                  onPressed: widget.onRemove,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.s300),
              child: switch (kind) {
                PropertyKind.size => _SizeSelector(entry: _entry),
                PropertyKind.dimensions => _DimensionFields(entry: _entry),
                PropertyKind.capacity => _PropertyTextField(
                    entry: _entry,
                    field: PropertyField.value,
                    label: _strings.value,
                    semanticLabel: _strings.inLiters,
                    suffixText: 'L',
                    isNumber: true,
                  ),
                PropertyKind.color => _PropertyTextField(
                    entry: _entry,
                    field: PropertyField.value,
                    label: _strings.value,
                    semanticLabel: _strings.color,
                  ),
                PropertyKind.purchaseDate => _DateField(entry: _entry, today: widget.today),
                PropertyKind.custom => _CustomFields(entry: _entry),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SizeSelector extends StatelessWidget {
  const _SizeSelector({required this.entry});

  final PropertyEntry entry;

  @override
  Widget build(BuildContext context) => AppChoiceSelector<ItemSize?>(
        label: _strings.size,
        showLabel: false,
        padding: EdgeInsets.zero,
        options: <AppChoice<ItemSize?>>[
          for (final (ItemSize size, String label) in <(ItemSize, String)>[
            (ItemSize.small, _strings.sizeShortSmall),
            (ItemSize.medium, _strings.sizeShortMedium),
            (ItemSize.large, _strings.sizeShortLarge),
          ])
            AppChoice<ItemSize?>(value: size, label: label, semanticLabel: sizeName(size)),
        ],
        selected: entry.size,
        onChanged: (ItemSize? size) => context.read<ItemFormCubit>().updateProperty(entry.copyWith(size: size)),
      );
}

class _DimensionFields extends StatelessWidget {
  const _DimensionFields({required this.entry});

  final PropertyEntry entry;

  @override
  Widget build(BuildContext context) => FieldRow(
        spacing: AppSpacing.sm,
        children: <Widget>[
          for (final (PropertyField field, String label) in <(PropertyField, String)>[
            (PropertyField.height, _strings.height),
            (PropertyField.width, _strings.width),
            (PropertyField.depth, _strings.depth),
          ])
            _PropertyTextField(
              entry: entry,
              field: field,
              label: label,
              semanticLabel: _strings.inCentimeters(measure: label),
              suffixText: 'cm',
              isNumber: true,
            ),
        ],
      );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.entry, required this.today});

  final PropertyEntry entry;
  final DateTime Function() today;

  /// El primer año que ofrece el calendario.
  static const int _firstYear = 1950;

  Future<void> _pick(BuildContext context) async {
    final ItemFormCubit cubit = context.read<ItemFormCubit>();
    final DateTime day = today();
    final DateTime local = DateTime(day.year, day.month, day.day);
    final DateTime? current = entry.day;
    final AppDateChoice? choice = await showAppDateSheet(
      context,
      texts: AppDateSheetTexts(
        title: _strings.purchaseDate,
        fieldLabel: _strings.typeDate,
        fieldHint: _strings.typeDateHint,
        invalidDate: _strings.invalidDate,
        save: itemTrackerStrings.itemTracker.form.save,
        calendar: _strings.calendar,
      ),
      options: <AppDateOption>[
        AppDateOption(label: _strings.today, date: local),
        AppDateOption(label: _strings.yesterday, date: DateTime(day.year, day.month, day.day - 1)),
      ],
      firstDate: DateTime(_firstYear),
      lastDate: local,
      initialDate: current == null ? null : DateTime(current.year, current.month, current.day),
    );
    if (choice?.date case final DateTime date?) {
      cubit.setPropertyDay(entry.id, date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? day = entry.day;
    return AppPickerField(
      label: _strings.date,
      value: day == null ? null : MaterialLocalizations.of(context).formatShortDate(day),
      placeholder: _strings.noDate,
      icon: AppIcons.calendar,
      semanticHint: _strings.changeDate,
      onTap: () => unawaited(_pick(context)),
    );
  }
}

class _CustomFields extends StatelessWidget {
  const _CustomFields({required this.entry});

  final PropertyEntry entry;

  @override
  Widget build(BuildContext context) {
    final ItemFormCubit cubit = context.read<ItemFormCubit>();
    final CustomValueType type = entry.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.s300,
      children: <Widget>[
        _PropertyTextField(
          entry: entry,
          field: PropertyField.name,
          label: _strings.name,
          hint: _strings.customHint,
        ),
        AppChoiceSelector<CustomValueType>(
          label: _strings.type,
          padding: EdgeInsets.zero,
          options: <AppChoice<CustomValueType>>[
            AppChoice<CustomValueType>(value: CustomValueType.text, label: _strings.typeText),
            AppChoice<CustomValueType>(value: CustomValueType.number, label: _strings.typeNumber),
            AppChoice<CustomValueType>(value: CustomValueType.boolean, label: _strings.typeBoolean),
          ],
          selected: type,
          onChanged: (CustomValueType type) => cubit.updateProperty(entry.copyWith(type: type)),
        ),
        if (type == CustomValueType.boolean)
          AppSwitchTile(
            title: _strings.value,
            value: entry.flag,
            onChanged: (bool flag) => cubit.updateProperty(entry.copyWith(flag: flag)),
          )
        else
          _PropertyTextField(
            entry: entry,
            field: PropertyField.value,
            label: _strings.value,
            isNumber: type == CustomValueType.number,
          ),
      ],
    );
  }
}

/// Campo de texto de una propiedad: guarda lo escrito en su tarjeta y lo
/// valida con las reglas de Guardar.
class _PropertyTextField extends StatefulWidget {
  const _PropertyTextField({
    required this.entry,
    required this.field,
    required this.label,
    this.semanticLabel,
    this.hint,
    this.suffixText,
    this.isNumber = false,
  });

  final PropertyEntry entry;
  final PropertyField field;
  final String label;
  final String? semanticLabel;
  final String? hint;
  final String? suffixText;
  final bool isNumber;

  @override
  State<_PropertyTextField> createState() => _PropertyTextFieldState();
}

class _PropertyTextFieldState extends State<_PropertyTextField> {
  late final TextEditingController _controller = TextEditingController(text: _entry.text(_field));
  final GlobalKey<AppTextFieldState> _fieldKey = GlobalKey<AppTextFieldState>();

  PropertyEntry get _entry => widget.entry;

  PropertyField get _field => widget.field;

  /// Lo escrito puede ir por delante del estado del cubit.
  String? _validate(String? text) {
    final PropertyEntry current = _entry.withText(_field, text ?? '');
    final PropertyError? error = current.errorOf(_field, context.read<ItemFormCubit>().state.properties);
    return error == null ? null : propertyErrorMessage(error, current);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocListener<ItemFormCubit, ItemFormState>(
        // Otra tarjeta o el tipo de esta pueden cambiar si es válido: un nombre
        // que pasa a estar repetido, un texto que ya no es un número.
        listenWhen: (ItemFormState previous, ItemFormState current) => previous.properties != current.properties,
        listener: (BuildContext context, ItemFormState state) => _fieldKey.currentState?.revalidate(),
        child: AppTextField(
          key: _fieldKey,
          label: widget.label,
          semanticLabel: widget.semanticLabel,
          hint: widget.hint,
          suffixText: widget.suffixText,
          controller: _controller,
          validator: _validate,
          keyboardType: widget.isNumber ? const TextInputType.numberWithOptions(decimal: true, signed: true) : TextInputType.text,
          onChanged: (String text) => context.read<ItemFormCubit>().updateProperty(_entry.withText(_field, text)),
        ),
      );
}
