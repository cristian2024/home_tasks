import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/delete_item.dart';
import '../../i18n/strings.g.dart';
import '../code/item_code.dart';
import '../common/add_identifier.dart';
import '../common/item_tracker_l10n.dart';
import '../common/property_l10n.dart';
import '../common/out_of_stock_badge.dart';
import '../item_tracker_routes.dart';
import 'item_detail_cubit.dart';

class ItemDetailScreen extends StatelessWidget {
  const ItemDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    return BlocConsumer<ItemDetailCubit, ItemDetailState>(
      listenWhen: (ItemDetailState previous, ItemDetailState current) =>
          current.quantityError != null &&
          previous.quantityError != current.quantityError,
      listener: (BuildContext context, ItemDetailState state) =>
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(errorMessage(state.quantityError!))),
            ),
      builder: (BuildContext context, ItemDetailState state) {
        final HouseholdItem? item = state.item;
        return Scaffold(
          appBar: AppTopBar(
            title: Text(item?.name ?? detailStrings.title),
            actions: <Widget>[
              if (item != null)
                AppIconButton(
                  icon: AppIcons.pencil,
                  tooltip: detailStrings.edit,
                  onPressed: () =>
                      _pushSaved(context, ItemTrackerRoutes.edit(item.id)),
                ),
              if (item != null && state.status == ItemDetailStatus.loaded)
                AppIconButton(
                  icon: AppIcons.trash2,
                  tooltip: detailStrings.delete,
                  onPressed: () => _delete(context, state, item),
                ),
            ],
          ),
          body: switch (state.status) {
            ItemDetailStatus.loading => const AppLoadingView(),
            ItemDetailStatus.missing => AppStatusView(
              icon: AppIcons.search,
              title: detailStrings.missingTitle,
              message: detailStrings.missingMessage,
            ),
            ItemDetailStatus.loaded => _DetailBody(state: state, item: item!),
          },
        );
      },
    );
  }

  /// Confirma el borrado. Si el objeto contiene otros, pregunta qué hacer con
  /// ellos. Al borrarlo vuelve a la pantalla anterior (o al listado).
  Future<void> _delete(
    BuildContext context,
    ItemDetailState state,
    HouseholdItem item,
  ) async {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final ItemDetailCubit cubit = context.read<ItemDetailCubit>();
    final HouseholdItem? container = state.path.lastOrNull;
    final DeletedContents? contents = state.children.isEmpty
        ? (await showAppConfirmDialog(
                context,
                title: detailStrings.deleteTitle(name: item.name),
                message: detailStrings.deleteMessage,
                confirmLabel: detailStrings.delete,
                destructive: true,
              ))
              ? DeletedContents.deleteAll
              : null
        : await showAppChoiceDialog<DeletedContents>(
            context,
            title: detailStrings.deleteTitle(name: item.name),
            message: detailStrings.deleteContentsMessage(
              n: state.descendantCount,
            ),
            options: <AppDialogOption<DeletedContents>>[
              AppDialogOption<DeletedContents>(
                value: DeletedContents.moveToParent,
                label: container == null
                    ? detailStrings.keepContentsLoose
                    : detailStrings.keepContentsIn(container: container.name),
              ),
              AppDialogOption<DeletedContents>(
                value: DeletedContents.deleteAll,
                label: detailStrings.deleteAll,
                destructive: true,
              ),
            ],
          );
    if (contents == null) {
      return;
    }
    final Object? error = await cubit.delete(contents);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? detailStrings.deleted(name: item.name)
                : errorMessage(error),
          ),
        ),
      );
    if (error == null) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(ItemTrackerRoutes.items);
      }
    }
  }
}

/// Abre [location] con la cantidad ya guardada: esa pantalla lee el objeto y,
/// si no, lo vería sin el último ajuste.
Future<void> _pushSaved(BuildContext context, String location) async {
  await context.read<ItemDetailCubit>().saveQuantity();
  if (context.mounted) {
    await context.push<String>(location);
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.state, required this.item});

  final ItemDetailState state;
  final HouseholdItem item;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      children: <Widget>[
        // La barra corta un nombre largo con el texto grande. Los lectores de
        // pantalla ya lo leen entero allí.
        if (AppTextScale.isLarge(context))
          ExcludeSemantics(
            child: Text(item.name, style: theme.textTheme.titleLarge),
          ),
        if (item.description.isNotEmpty)
          Text(
            item.description,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        if (item.quantity case final int quantity?)
          _QuantitySection(item: item, quantity: quantity),
        _LocationSection(state: state, item: item),
        if (state.isContainer) _ContentsSection(state: state, item: item),
        if (!item.properties.isEmpty)
          _PropertiesSection(properties: item.properties),
        _IdentifiersSection(state: state, item: item),
        _HistorySection(state: state, item: item),
      ],
    );
  }
}

/// Filas de una sección, en una tarjeta y separadas por líneas.
class _DetailGroup extends StatelessWidget {
  const _DetailGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (final (int index, Widget child) in children.indexed) ...<Widget>[
            if (index > 0) const Divider(height: AppSizes.strokeThin),
            child,
          ],
        ],
      ),
    );
  }
}

/// Cantidad ajustable sin abrir el formulario, con el aviso si está agotado.
class _QuantitySection extends StatelessWidget {
  const _QuantitySection({required this.item, required this.quantity});

  final HouseholdItem item;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$quantity$es quantityStrings =
        itemTrackerStrings.itemTracker.quantity;
    final String label = quantityStrings.label;
    final String unit = item.unit;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // El control ya dice la etiqueta y si está agotado.
          ExcludeSemantics(
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(label, style: Theme.of(context).textTheme.labelLarge),
                if (item.isOutOfStock) const OutOfStockBadge(),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppQuantityStepper(
            value: quantity,
            semanticLabel: label,
            decreaseTooltip: quantityStrings.decrease,
            increaseTooltip: quantityStrings.increase,
            format: (int value) => formatQuantity(value, unit),
            semanticFormat: (int value) => <String>[
              formatQuantity(value, unit),
              if (value == 0) quantityStrings.outOfStock.toLowerCase(),
            ].join(', '),
            onChanged: context.read<ItemDetailCubit>().setQuantity,
          ),
        ],
      ),
    );
  }
}

/// Contenedores navegables y acciones para mover el objeto.
class _LocationSection extends StatelessWidget {
  const _LocationSection({required this.state, required this.item});

  final ItemDetailState state;
  final HouseholdItem item;

  Future<void> _moveOut(BuildContext context, String containerName) async {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final ItemDetailCubit cubit = context.read<ItemDetailCubit>();
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: detailStrings.moveOutTitle,
      message: detailStrings.moveOutMessage(
        name: item.name,
        container: containerName,
      ),
      confirmLabel: detailStrings.moveOutConfirm,
    );
    if (!confirmed) {
      return;
    }
    final Object? error = await cubit.moveOut();
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? detailStrings.movedOut(name: containerName)
                : errorMessage(error),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final List<HouseholdItem> path = state.path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(detailStrings.location),
        if (path.isEmpty)
          Text(detailStrings.locationRoot)
        else
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final (int index, HouseholdItem container)
                  in path.indexed) ...<Widget>[
                if (index > 0) const ExcludeSemantics(child: Text('›')),
                // El botón ya se anuncia con su nombre; el aviso se leería en
                // el título de la sección.
                Tooltip(
                  excludeFromSemantics: true,
                  message: detailStrings.openContainer(name: container.name),
                  child: AppButton(
                    label: container.name,
                    variant: AppButtonVariant.text,
                    onPressed: () => context.push<void>(
                      ItemTrackerRoutes.detail(container.id),
                    ),
                  ),
                ),
              ],
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(
          label: detailStrings.move,
          icon: AppIcons.folderInput,
          variant: AppButtonVariant.secondary,
          size: AppButtonSize.medium,
          expand: true,
          onPressed: () => _pushSaved(context, ItemTrackerRoutes.move(item.id)),
        ),
        if (path.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: detailStrings.moveOut,
            icon: AppIcons.upload,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.medium,
            expand: true,
            onPressed: () => _moveOut(context, path.last.name),
          ),
        ],
      ],
    );
  }
}

/// Lo que contiene el objeto, con el aviso si supera el límite de niveles.
class _ContentsSection extends StatelessWidget {
  const _ContentsSection({required this.state, required this.item});

  final ItemDetailState state;
  final HouseholdItem item;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final ThemeData theme = Theme.of(context);
    final List<HouseholdItem> children = state.children;
    final bool canHoldMore = state.canHoldMore;
    final int maxDepth = state.maxDepth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(
          detailStrings.contents,
          trailing: AppButton(
            label: detailStrings.addInside,
            icon: AppIcons.plus,
            variant: AppButtonVariant.text,
            onPressed: canHoldMore
                ? () => context.push<String>(
                    ItemTrackerRoutes.createInside(item.id),
                  )
                : null,
          ),
        ),
        if (state.isOverflowing)
          AppCard(
            child: Row(
              children: <Widget>[
                Icon(AppIcons.triangleAlert, color: theme.colorScheme.error),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    detailStrings.overflowing(
                      depth: state.depth,
                      max: maxDepth,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (!canHoldMore)
          Text(
            detailStrings.full(max: maxDepth),
            style: theme.textTheme.bodySmall,
          ),
        if (children.isEmpty)
          Text(detailStrings.noContents)
        else
          _DetailGroup(
            children: <Widget>[
              for (final HouseholdItem child in children)
                AppSettingsTile(
                  icon: state.containerIds.contains(child.id)
                      ? AppIcons.archive
                      : AppIcons.box,
                  title: nameWithQuantity(child),
                  subtitle: child.isOutOfStock
                      ? itemTrackerStrings.itemTracker.quantity.outOfStock
                      : null,
                  onTap: () =>
                      context.push<void>(ItemTrackerRoutes.detail(child.id)),
                ),
            ],
          ),
      ],
    );
  }
}

class _PropertiesSection extends StatelessWidget {
  const _PropertiesSection({required this.properties});

  final ItemProperties properties;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      AppSectionHeader(itemTrackerStrings.itemTracker.properties.title),
      _DetailGroup(
        children: <Widget>[
          for (final ItemProperty property in properties.values)
            _PropertyTile(
              name: propertyName(property),
              value: propertyValue(context, property),
            ),
        ],
      ),
    ],
  );
}

class _PropertyTile extends StatelessWidget {
  const _PropertyTile({required this.name, required this.value});

  final String name;
  final String value;

  @override
  Widget build(BuildContext context) =>
      ListTile(title: Text(name), subtitle: value.isEmpty ? null : Text(value));
}

class _IdentifiersSection extends StatelessWidget {
  const _IdentifiersSection({required this.state, required this.item});

  final ItemDetailState state;
  final HouseholdItem item;

  Future<void> _remove(
    BuildContext context,
    PhysicalIdentifier identifier,
  ) async {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final ItemDetailCubit cubit = context.read<ItemDetailCubit>();
    final String type = identifierTypeLabel(identifier.type);
    final bool confirmed = await showAppConfirmDialog(
      context,
      title: detailStrings.removeIdentifierTitle,
      message: detailStrings.removeIdentifierMessage(
        type: type,
        value: identifier.rawValue,
      ),
      confirmLabel: detailStrings.removeIdentifierConfirm,
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    final Object? error = await cubit.removeIdentifier(identifier);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error == null
                ? detailStrings.identifierRemoved
                : errorMessage(error),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final List<PhysicalIdentifier> identifiers = state.identifiers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(
          detailStrings.identifiers,
          trailing: AppButton(
            label: detailStrings.addIdentifier,
            icon: AppIcons.link,
            variant: AppButtonVariant.text,
            onPressed: () => unawaited(
              addIdentifier(context, itemId: item.id, itemName: item.name),
            ),
          ),
        ),
        if (identifiers.isEmpty)
          Text(detailStrings.noIdentifiers)
        else
          _DetailGroup(
            children: <Widget>[
              for (final PhysicalIdentifier identifier in identifiers)
                _IdentifierTile(
                  identifier: identifier,
                  itemName: item.name,
                  onRemove: () => _remove(context, identifier),
                ),
            ],
          ),
      ],
    );
  }
}

class _IdentifierTile extends StatelessWidget {
  const _IdentifierTile({
    required this.identifier,
    required this.itemName,
    required this.onRemove,
  });

  final PhysicalIdentifier identifier;
  final String itemName;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final IdentifierType kind = identifier.type;
    final String rawValue = identifier.rawValue;
    final String type = identifierTypeLabel(kind);
    final String value = formatIdentifierValue(rawValue);
    return AppSettingsTile(
      icon: identifierTypeIcon(kind),
      title: type,
      subtitle: value,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (ItemCode.of(rawValue: rawValue, type: kind) != null)
            AppIconButton(
              icon: AppIcons.maximize2,
              tooltip: itemTrackerStrings.itemTracker.code.showLarge(
                type: type,
                value: value,
              ),
              variant: AppIconButtonVariant.subtle,
              onPressed: () => context.push<void>(
                ItemTrackerRoutes.code(identifier.itemId, (
                  rawValue: rawValue,
                  type: kind,
                ), name: itemName),
              ),
            ),
          AppIconButton(
            icon: AppIcons.unlink,
            tooltip: itemTrackerStrings.itemTracker.detail.removeIdentifier(
              type: type,
              value: value,
            ),
            variant: AppIconButtonVariant.subtle,
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({required this.state, required this.item});

  final ItemDetailState state;
  final HouseholdItem item;

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$detail$es detailStrings =
        itemTrackerStrings.itemTracker.detail;
    final ThemeData theme = Theme.of(context);
    final List<ItemEvent> events = state.events;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSectionHeader(
          detailStrings.history,
          trailing: AppButton(
            label: detailStrings.addEvent,
            icon: AppIcons.plus,
            variant: AppButtonVariant.text,
            onPressed: () =>
                context.push<void>(ItemTrackerRoutes.addEvent(item.id)),
          ),
        ),
        Text(
          detailStrings.eventsCount(n: events.length),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (events.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          _DetailGroup(
            children: <Widget>[
              for (final ItemEvent event in events) _EventTile(event: event),
            ],
          ),
        ],
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event});

  final ItemEvent event;

  @override
  Widget build(BuildContext context) {
    final ({String? subtitle, String title}) text = describeEvent(event);
    return AppSettingsTile(
      icon: event.isTechnical ? AppIcons.history : AppIcons.stickyNote,
      title: text.title,
      subtitle: <String>[
        ?text.subtitle,
        formatTimestamp(context, event.timestamp),
      ].join('\n'),
      compact: true,
    );
  }
}
