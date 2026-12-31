import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../i18n/strings.g.dart';
import '../common/item_tracker_l10n.dart';
import '../common/out_of_stock_badge.dart';
import '../item_tracker_routes.dart';
import 'item_list_cubit.dart';

class ItemListScreen extends StatelessWidget {
  const ItemListScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final String? itemId = await context.push<String>(ItemTrackerRoutes.create);
    if (itemId != null && context.mounted) {
      await context.push<void>(ItemTrackerRoutes.detail(itemId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ItemTrackerTranslations$itemTracker$list$es listStrings = itemTrackerStrings.itemTracker.list;
    return Scaffold(
      appBar: AppTopBar(
        title: Text(listStrings.title),
        actions: <Widget>[
          BlocSelector<ItemListCubit, ItemListState, bool>(
            selector: (ItemListState state) => state.loading || state.all.isEmpty,
            builder: (BuildContext context, bool empty) => empty
                ? const SizedBox.shrink()
                : AppIconButton(icon: AppIcons.plus, tooltip: listStrings.create, onPressed: () => _create(context)),
          ),
        ],
      ),
      body: BlocBuilder<ItemListCubit, ItemListState>(
        builder: (BuildContext context, ItemListState state) {
          if (state.loading) {
            return const AppLoadingView();
          }
          if (state.all.isEmpty) {
            return AppStatusView(
              icon: AppIcons.box,
              title: listStrings.emptyTitle,
              message: listStrings.emptyMessage,
              action: AppButton(
                label: listStrings.create,
                icon: AppIcons.plus,
                size: AppButtonSize.medium,
                onPressed: () => _create(context),
              ),
            );
          }
          final List<HouseholdItem> visible = state.visible;
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
                child: AppTextField(
                  label: listStrings.search,
                  prefixIcon: AppIcons.search,
                  textInputAction: TextInputAction.search,
                  onChanged: context.read<ItemListCubit>().search,
                ),
              ),
              Expanded(
                child: visible.isEmpty
                    ? AppStatusView(icon: AppIcons.search, title: listStrings.noResults)
                    : ItemCardList(
                        items: visible,
                        isContainerBuilder: (HouseholdItem item) => state.tree.isContainer(item.id),
                        showQuantity: true,
                        semanticLabelBuilder: (HouseholdItem item) =>
                            state.tree.isContainer(item.id) ? listStrings.containerLabel(name: item.name) : item.name,
                        subtitleBuilder: (HouseholdItem item) => <String>[
                          if (state.tree.isContainer(item.id))
                            listStrings.contents(n: state.tree.childrenOf(item.id).length),
                          formatItemPath(state.tree.pathOf(item.id)),
                        ].where((String part) => part.isNotEmpty).join(' · '),
                        onSelected: (HouseholdItem item) => context.push<void>(ItemTrackerRoutes.detail(item.id)),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Lista de tarjetas de objetos, compartida por el listado, "Asociar" y
/// "Mover a…".
class ItemCardList extends StatelessWidget {
  const ItemCardList({
    super.key,
    required this.items,
    required this.onSelected,
    this.semanticLabelBuilder,
    this.subtitleBuilder,
    this.enabledBuilder,
    this.isContainerBuilder,
    this.showQuantity = false,
  });

  final List<HouseholdItem> items;
  final ValueChanged<HouseholdItem>? onSelected;
  final String Function(HouseholdItem item)? semanticLabelBuilder;

  /// Subtítulo de cada tarjeta; por defecto, la descripción.
  final String Function(HouseholdItem item)? subtitleBuilder;

  /// Si se puede elegir el objeto; por defecto, todos.
  final bool Function(HouseholdItem item)? enabledBuilder;

  /// Si el objeto lleva el icono de contenedor; por defecto, si está marcado.
  final bool Function(HouseholdItem item)? isContainerBuilder;

  /// Si se muestra la cantidad junto al nombre y si está agotado.
  final bool showQuantity;

  /// Lo que en pantalla separan símbolos o líneas, con comas al leerlo.
  static final RegExp _separators = RegExp(r' [·›] |\n');

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    // Explícito para que un destino desactivado siga mostrando el motivo con
    // contraste suficiente: ListTile lo pintaría con el color desactivado.
    final TextStyle subtitleStyle = TextStyle(color: colors.textSecondary);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
      itemBuilder: (BuildContext context, int index) {
        final HouseholdItem item = items[index];
        final String subtitle = subtitleBuilder?.call(item) ?? item.description;
        final bool selectable = onSelected != null && (enabledBuilder?.call(item) ?? true);
        final String semanticLabel = semanticLabelBuilder?.call(item) ?? item.name;
        final bool isContainer = isContainerBuilder?.call(item) ?? item.isContainer;
        final int? quantity = showQuantity ? item.quantity : null;
        final bool outOfStock = quantity == 0;
        return AppCard(
          semanticLabel: <String>[
            semanticLabel,
            if (outOfStock)
              itemTrackerStrings.itemTracker.quantity.outOfStock.toLowerCase()
            else if (quantity != null)
              formatQuantity(quantity, item.unit),
            if (subtitle.isNotEmpty) subtitle.replaceAll(_separators, ', '),
          ].join(', '),
          onTap: selectable ? () => onSelected!(item) : null,
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.s300, AppSpacing.sm, AppSpacing.s300),
          child: ExcludeSemantics(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              minVerticalPadding: AppSpacing.s0,
              minTileHeight: AppSizes.iconMedium,
              enabled: onSelected == null || selectable,
              leading: Icon(isContainer ? AppIcons.archive : AppIcons.box),
              title: Text(showQuantity ? nameWithQuantity(item) : item.name),
              subtitle: subtitle.isEmpty && !outOfStock
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (subtitle.isNotEmpty)
                          Text(subtitle, style: subtitleStyle, maxLines: 3, overflow: TextOverflow.ellipsis),
                        if (outOfStock) const OutOfStockBadge(),
                      ],
                    ),
              trailing: selectable ? Icon(AppIcons.chevronRight, size: AppSizes.iconCompact, color: colors.textTertiary) : null,
            ),
          ),
        );
      },
    );
  }
}
