import 'package:core_ui/core_ui.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

/// Galería del sistema de diseño. Permite cambiar tema, idioma y escala de
/// texto para revisar los componentes en todas las combinaciones del §14.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  final LocalizationCoordinator _localization =
      LocalizationCoordinator.instance;
  ThemeMode _themeMode = ThemeMode.light;
  double _textScale = 1;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: _localization.languageCode,
      builder: (BuildContext context, String languageCode, _) => MaterialApp(
        title: 'design_system',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _themeMode,
        locale: Locale(languageCode),
        supportedLocales: LocalizationCoordinator.supportedLocales,
        localizationsDelegates: LocalizationCoordinator.localizationsDelegates,
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(_textScale)),
          child: child!,
        ),
        home: _GalleryPage(
          isDark: _themeMode == ThemeMode.dark,
          languageCode: languageCode,
          textScale: _textScale,
          onDarkChanged: (bool dark) => setState(
            () => _themeMode = dark ? ThemeMode.dark : ThemeMode.light,
          ),
          onLanguageChanged: _localization.setLanguage,
          onTextScaleChanged: (double scale) =>
              setState(() => _textScale = scale),
        ),
      ),
    );
  }
}

class _GalleryPage extends StatelessWidget {
  const _GalleryPage({
    required this.isDark,
    required this.languageCode,
    required this.textScale,
    required this.onDarkChanged,
    required this.onLanguageChanged,
    required this.onTextScaleChanged,
  });

  final bool isDark;
  final String languageCode;
  final double textScale;
  final ValueChanged<bool> onDarkChanged;
  final ValueChanged<String> onLanguageChanged;
  final ValueChanged<double> onTextScaleChanged;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('design_system')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: <Widget>[
          const AppSectionHeader('Ajustes de la galería'),
          SwitchListTile(
            title: const Text('Tema oscuro'),
            value: isDark,
            onChanged: onDarkChanged,
          ),
          ListTile(
            title: const Text('Idioma'),
            trailing: SegmentedButton<String>(
              segments: const <ButtonSegment<String>>[
                ButtonSegment<String>(value: 'es', label: Text('ES')),
                ButtonSegment<String>(value: 'en', label: Text('EN')),
              ],
              selected: <String>{languageCode},
              onSelectionChanged: (Set<String> selection) =>
                  onLanguageChanged(selection.single),
            ),
          ),
          ListTile(
            title: Text('Escala de texto: ${(textScale * 100).round()} %'),
          ),
          Slider(
            value: textScale,
            min: 1,
            max: 2,
            divisions: 4,
            label: '${(textScale * 100).round()} %',
            onChanged: onTextScaleChanged,
          ),
          const Divider(),
          const AppSectionHeader('Colores'),
          const Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              _Swatch('violet700', AppColors.violet700),
              _Swatch('violet400', AppColors.violet400),
              _Swatch('neutral50', AppColors.neutral50),
              _Swatch('neutral950', AppColors.neutral950),
              _Swatch('red700', AppColors.red700),
              _Swatch('amber700', AppColors.amber700),
            ],
          ),
          const AppSectionHeader('Espaciados'),
          for (final (String name, double value) in const <(String, double)>[
            ('xs', AppSpacing.xs),
            ('sm', AppSpacing.sm),
            ('md', AppSpacing.md),
            ('lg', AppSpacing.lg),
            ('xl', AppSpacing.xl),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                children: <Widget>[
                  SizedBox(width: 48, child: Text(name)),
                  Container(
                    width: value * 4,
                    height: AppSpacing.sm,
                    color: AppColors.violet700,
                  ),
                ],
              ),
            ),
          const AppSectionHeader('Botones'),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: <Widget>[
              AppButton(label: commonStrings.common.save, onPressed: () {}),
              AppButton(
                label: commonStrings.common.retry,
                icon: AppIcons.refreshCw,
                variant: AppButtonVariant.secondary,
                onPressed: () {},
              ),
              AppButton(
                label: commonStrings.common.confirm,
                icon: AppIcons.download,
                variant: AppButtonVariant.outline,
                onPressed: () {},
              ),
              AppButton(
                label: commonStrings.common.cancel,
                variant: AppButtonVariant.text,
                onPressed: () {},
              ),
              AppButton(
                label: commonStrings.common.save,
                isLoading: true,
                onPressed: () {},
              ),
              AppButton(label: commonStrings.common.save, onPressed: null),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: <Widget>[
              AppIconButton(
                icon: AppIcons.pencil,
                tooltip: 'Editar',
                onPressed: () {},
              ),
              AppIconButton(
                icon: AppIcons.plus,
                tooltip: 'Añadir',
                variant: AppIconButtonVariant.filled,
                onPressed: () {},
              ),
              AppIconButton(
                icon: AppIcons.scanLine,
                tooltip: 'Escanear',
                variant: AppIconButtonVariant.tonal,
                onPressed: () {},
              ),
            ],
          ),
          const AppSectionHeader('Campos de texto'),
          const AppTextField(label: 'Nombre', hint: 'Caja de almacenamiento'),
          const SizedBox(height: AppSpacing.md),
          AppTextField(
            label: 'Código',
            errorText: commonStrings.common.requiredField,
          ),
          const SizedBox(height: AppSpacing.md),
          const _CopiedFieldDemo(),
          const AppSectionHeader('Notas y pasos'),
          const AppNote(icon: AppIcons.lock, text: 'Los datos van cifrados.'),
          const SizedBox(height: AppSpacing.s300),
          AppNote(
            icon: AppIcons.triangleAlert,
            tone: AppNoteTone.warning,
            text: 'El servidor no acepta los datos guardados.',
            actionLabel: 'Revisar los datos',
            onAction: () {},
          ),
          const SizedBox(height: AppSpacing.s300),
          AppStepsCard(
            icon: AppIcons.monitor,
            title: 'Primero, en un ordenador',
            steps: const <String>[
              'Crea el servidor: un proyecto gratuito en supabase.com.',
              'Pega en él el archivo que trae la guía.',
              'Copia la dirección y la clave pública.',
            ],
            actionLabel: 'Enviarme la guía',
            onAction: () {},
            secondaryLabel: 'Abrirla aquí',
            onSecondary: () {},
          ),
          const AppSectionHeader('Tarjetas'),
          AppCard(
            semanticLabel: 'Caja de Almacenamiento Ropa Invierno',
            onTap: () {},
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(AppIcons.box),
              title: Text('Caja de Almacenamiento Ropa Invierno'),
              subtitle: Text('Estante superior del armario principal'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppModuleCard(
            icon: AppIcons.shoppingCart,
            title: 'Lista de compras',
            summary: '5 cosas por comprar',
            badges: const <Widget>[
              AppBadge(
                label: '2 urgentes',
                tone: AppBadgeTone.critical,
                icon: AppIcons.exclamation,
              ),
            ],
            onTap: () {},
          ),
          const SizedBox(height: AppSpacing.sm),
          AppModuleCard(
            icon: AppIcons.scanLine,
            title: 'Seguimiento de Objetos',
            summary: '12 objetos registrados',
            actions: <Widget>[
              AppButton(
                label: 'Escanear',
                icon: AppIcons.scanLine,
                onPressed: () {},
              ),
              AppButton(
                label: 'Ver objetos',
                icon: AppIcons.box,
                variant: AppButtonVariant.secondary,
                onPressed: () {},
              ),
            ],
          ),
          AppSettingsSection(
            title: 'Ajustes',
            children: <Widget>[
              AppChoiceSelector<bool>(
                label: 'Tema',
                icon: AppIcons.palette,
                options: const <AppChoice<bool>>[
                  AppChoice<bool>(value: false, label: 'Claro'),
                  AppChoice<bool>(value: true, label: 'Oscuro'),
                ],
                selected: isDark,
                onChanged: onDarkChanged,
              ),
              AppSettingsTile(
                icon: AppIcons.layoutGrid,
                title: 'Módulos',
                onTap: () {},
              ),
              AppSettingsTile(
                icon: AppIcons.logOut,
                title: 'Salir del hogar',
                destructive: true,
                onTap: () {},
              ),
              const AppSettingsTile(
                icon: AppIcons.arrowUpDown,
                title: 'Exportar / importar datos',
                subtitle: 'Próximamente',
                enabled: false,
              ),
            ],
          ),
          const AppSectionHeader('Listas'),
          const _ListsDemo(),
          const AppSectionHeader('Objetos'),
          const _ItemsDemo(),
          const AppSectionHeader('Diálogos'),
          Builder(
            builder: (BuildContext context) => AppButton(
              label: 'Mostrar confirmación',
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                final bool confirmed = await showAppConfirmDialog(
                  context,
                  title: '¿Eliminar objeto?',
                  message: 'Esta acción no se puede deshacer.',
                  destructive: true,
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(confirmed ? 'Confirmado' : 'Cancelado'),
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Builder(
            builder: (BuildContext context) => AppButton(
              label: 'Mostrar opciones',
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                final String? choice = await showAppChoiceDialog<String>(
                  context,
                  title: '¿Borrar la caja?',
                  message: 'Contiene 3 objetos.',
                  options: const <AppDialogOption<String>>[
                    AppDialogOption<String>(
                      value: 'Sacar el contenido',
                      label: 'Sacar el contenido',
                    ),
                    AppDialogOption<String>(
                      value: 'Borrar todo',
                      label: 'Borrar todo',
                      destructive: true,
                    ),
                  ],
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(choice ?? 'Cancelado')),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Builder(
            builder: (BuildContext context) => AppButton(
              label: 'Mostrar el menú',
              variant: AppButtonVariant.secondary,
              onPressed: () async {
                final String? action = await showAppActionSheet<String>(
                  context,
                  label: 'Más opciones',
                  actions: const <AppSheetAction<String>>[
                    AppSheetAction<String>(
                      value: 'Categorías',
                      label: 'Categorías',
                      icon: AppIcons.tag,
                    ),
                    AppSheetAction<String>(
                      value: 'Exportar',
                      label: 'Exportar',
                      icon: AppIcons.share,
                    ),
                    AppSheetAction<String>(
                      value: 'Borrar hechas',
                      label: 'Borrar hechas',
                      icon: AppIcons.trash,
                      destructive: true,
                    ),
                  ],
                );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(action ?? 'Cancelado')),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Borrar tarea',
            icon: AppIcons.trash,
            variant: AppButtonVariant.dangerText,
            onPressed: () {},
          ),
          const AppSectionHeader('Fechas'),
          const _DateDemo(),
          const AppSectionHeader('Sincronización'),
          const _SyncDemo(),
          const AppSectionHeader('Estados'),
          SizedBox(
            height: 320,
            child: AppCard(
              child: AppStatusView(
                icon: AppIcons.search,
                title: 'Identificador no registrado',
                message: 'Este código no está asociado a ningún objeto.',
                action: AppButton(
                  label: commonStrings.common.retry,
                  onPressed: () {},
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const SizedBox(height: 96, child: AppCard(child: AppLoadingView())),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 64,
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(AppRadii.small),
            border: Border.all(color: theme.colorScheme.outline),
          ),
        ),
        Text(name, style: theme.textTheme.labelSmall),
      ],
    );
  }
}

/// Filtros por categoría y filas marcables, como en una lista de compras.
class _ListsDemo extends StatefulWidget {
  const _ListsDemo();

  @override
  State<_ListsDemo> createState() => _ListsDemoState();
}

class _ListsDemoState extends State<_ListsDemo> {
  static const List<AppChoice<String>> _categoryOptions = <AppChoice<String>>[
    AppChoice<String>(value: 'food', label: 'Comida'),
    AppChoice<String>(value: 'cleaning', label: 'Limpieza'),
    AppChoice<String>(value: 'home', label: 'Hogar', icon: AppIcons.house),
    AppChoice<String>(value: 'bath', label: 'Baño'),
    AppChoice<String>(value: 'pets', label: 'Mascotas'),
    AppChoice<String>(value: 'other', label: 'Otros'),
  ];

  final TextEditingController _newItem = TextEditingController();
  Set<String> _categories = <String>{'food'};
  bool _eggsBought = false;
  bool _milkDeleted = false;
  bool _composing = false;
  String _destination = 'food';
  final List<String> _added = <String>[];

  @override
  void dispose() {
    _newItem.dispose();
    super.dispose();
  }

  void _add(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    setState(() => _added.add(trimmed));
    _newItem.clear();
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPinnedPanel(
            footer: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                AppButton(
                  label: 'Restablecer',
                  variant: AppButtonVariant.text,
                  onPressed: _categories.isEmpty
                      ? null
                      : () => setState(() => _categories = <String>{}),
                ),
                AppButton(
                  label: 'Listo · 3',
                  variant: AppButtonVariant.secondary,
                  size: AppButtonSize.small,
                  onPressed: () {},
                ),
              ],
            ),
            child: AppFilterChips<String>(
              label: 'Categorías',
              options: _categoryOptions,
              selected: _categories,
              maxVisible: 4,
              moreLabel: (int hidden) => '$hidden más',
              onChanged: (Set<String> categories) =>
                  setState(() => _categories = categories),
            ),
          ),
          AppCheckTile(
            title: 'Huevos',
            subtitle: '2 docenas',
            value: _eggsBought,
            checkboxLabel: 'Marcar como comprado',
            onChanged: (bool bought) => setState(() => _eggsBought = bought),
            badges: const <Widget>[
              AppBadge(
                label: 'Inmediata',
                tone: AppBadgeTone.critical,
                icon: AppIcons.exclamation,
              ),
              AppBadge(label: 'Toca pronto', tone: AppBadgeTone.warning),
              AppBadge(label: 'Comida'),
              AppBadge(label: 'Activo', tone: AppBadgeTone.success),
              AppBadge(label: 'Aplicada ahora', tone: AppBadgeTone.brand),
            ],
          ),
          if (!_milkDeleted)
            AppSwipeToDelete(
              label: 'Borrar',
              onDelete: () => setState(() => _milkDeleted = true),
              child: AppCheckTile(
                title: 'Leche',
                subtitle: '2 litros · desliza a la izquierda para borrar',
                value: false,
                checkboxLabel: 'Marcar «Leche» como comprado',
                onChanged: (bool _) {},
                onTap: () {},
                action: AppTileAction(
                  icon: AppIcons.pencil,
                  tooltip: 'Editar «Leche»',
                  onPressed: () {},
                ),
                semanticLabel: 'Leche, 2 litros. Editar',
                semanticActions: <CustomSemanticsAction, VoidCallback>{
                  const CustomSemanticsAction(label: 'Borrar «Leche»'): () =>
                      setState(() => _milkDeleted = true),
                },
              ),
            )
          else
            AppButton(
              label: 'Recuperar «Leche»',
              variant: AppButtonVariant.text,
              onPressed: () => setState(() => _milkDeleted = false),
            ),
          for (final (int index, String name) in _added.indexed)
            AppCheckTile(
              title: name,
              value: false,
              checkboxLabel: 'Marcar «$name» como comprado',
              onChanged: (bool _) {},
              highlighted: index == _added.length - 1,
            ),
          if (_composing)
            AppComposeBar<String>(
              label: 'Nombre del ítem nuevo',
              hint: 'Ej.: Leche',
              controller: _newItem,
              submitTooltip: 'Añadir',
              closeTooltip: 'Cerrar el campo',
              onSubmitted: _add,
              onClose: () => setState(() => _composing = false),
              destinationLabel: 'Se añadirá a',
              destinations: _categoryOptions,
              selectedDestination: _destination,
              destinationSemanticLabel:
                  'Categoría del ítem nuevo: '
                  '${_categoryOptions.firstWhere((AppChoice<String> option) => option.value == _destination).label}. Cambiar',
              onDestinationChanged: (String value) =>
                  setState(() => _destination = value),
            )
          else
            AppButton(
              label: 'Añadir ítem',
              icon: AppIcons.plus,
              variant: AppButtonVariant.secondary,
              onPressed: () => setState(() => _composing = true),
            ),
        ],
      ),
    );
  }
}

class _ItemsDemo extends StatefulWidget {
  const _ItemsDemo();

  @override
  State<_ItemsDemo> createState() => _ItemsDemoState();
}

class _ItemsDemoState extends State<_ItemsDemo> {
  static const double _sampleHeight = 93.0;

  bool _container = false;
  int _quantity = 2;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: <Widget>[
        AppSwitchTile(
          title: 'Puede contener objetos',
          subtitle: 'Cajas, cajones, estantes…',
          value: _container,
          onChanged: (bool container) => setState(() => _container = container),
        ),
        AppQuantityStepper(
          value: _quantity,
          onChanged: (int quantity) => setState(() => _quantity = quantity),
          semanticLabel: 'Cantidad',
          decreaseTooltip: 'Quitar una',
          increaseTooltip: 'Añadir una',
          format: (int count) => '$count pilas',
        ),
        const AppCodeView(
          caption: '2 034819 273650',
          child: SizedBox(
            width: AppCodeView.contentWidth,
            height: _sampleHeight,
            child: ColoredBox(color: AppCodeView.foregroundColor),
          ),
        ),
      ],
    );
  }
}

class _SyncDemo extends StatefulWidget {
  const _SyncDemo();

  @override
  State<_SyncDemo> createState() => _SyncDemoState();
}

class _SyncDemoState extends State<_SyncDemo> {
  AppSyncTone _tone = AppSyncTone.idle;
  String _applied = 'a';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        AppSyncStatusCard(
          tone: _tone,
          title: switch (_tone) {
            AppSyncTone.off => 'Sin hogar',
            AppSyncTone.idle => 'Sincronizado hace 5 min',
            AppSyncTone.syncing => 'Sincronizando…',
            AppSyncTone.error => 'No se pudo sincronizar',
          },
          details: const <String>[
            '2 cambios pendientes',
            '1 dispositivo a la vista',
          ],
          message: _tone == AppSyncTone.error
              ? 'El otro dispositivo no respondió.'
              : null,
          actionLabel: 'Cambiar estado',
          onAction: () => setState(
            () => _tone = AppSyncTone
                .values[(_tone.index + 1) % AppSyncTone.values.length],
          ),
        ),
        AppConflictCard<String>(
          title: 'Etiqueta en dos objetos',
          message: 'La misma etiqueta NFC se asoció a la vez a dos objetos.',
          options: const <AppConflictOption<String>>[
            AppConflictOption<String>(
              value: 'a',
              label: 'Caja A',
              description: 'La etiqueta queda en «Caja A».',
            ),
            AppConflictOption<String>(
              value: 'b',
              label: 'Caja B',
              description: 'La etiqueta queda en «Caja B».',
            ),
          ],
          applied: _applied,
          appliedLabel: 'Aplicada ahora',
          onSelected: (String value) => setState(() => _applied = value),
          keepLabel: 'Dejarlo así',
          onKeep: () {},
        ),
      ],
    );
  }
}

class _DateDemo extends StatefulWidget {
  const _DateDemo();

  @override
  State<_DateDemo> createState() => _DateDemoState();
}

class _DateDemoState extends State<_DateDemo> {
  DateTime? _date;

  Future<void> _pick() async {
    final DateTime today = DateUtils.dateOnly(DateTime.now());
    final AppDateChoice? choice = await showAppDateSheet(
      context,
      texts: const AppDateSheetTexts(
        title: 'Fecha límite',
        fieldLabel: 'Escribir la fecha',
        fieldHint: 'Ej.: 12/11/2026',
        invalidDate: 'Esa fecha no existe. Escríbela como 12/11/2026.',
        save: 'Guardar',
        calendar: 'Abrir calendario',
        remove: 'Quitar fecha',
      ),
      options: <AppDateOption>[
        AppDateOption(label: 'Hoy', date: today),
        AppDateOption(
          label: 'Mañana',
          date: today.add(const Duration(days: 1)),
        ),
        AppDateOption(
          label: 'En una semana',
          date: today.add(const Duration(days: 7)),
        ),
      ],
      firstDate: DateTime(today.year - 1),
      lastDate: DateTime(today.year + 5),
      initialDate: _date,
    );
    if (choice != null) {
      setState(() => _date = choice.date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DateTime? date = _date;
    return AppPickerField(
      label: 'Fecha',
      placeholder: 'Sin fecha',
      value: date == null
          ? null
          : MaterialLocalizations.of(context).formatMediumDate(date),
      icon: AppIcons.calendar,
      semanticHint: 'Cambiar',
      onTap: _pick,
    );
  }
}

/// Campo para un dato que se copia, con «Pegar», y su estado bloqueado.
class _CopiedFieldDemo extends StatefulWidget {
  const _CopiedFieldDemo();

  @override
  State<_CopiedFieldDemo> createState() => _CopiedFieldDemoState();
}

class _CopiedFieldDemoState extends State<_CopiedFieldDemo> {
  static const String _example =
      'https://un-proyecto-de-ejemplo-con-un-nombre-largo.example';

  final TextEditingController _controller = TextEditingController();
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.s300,
    children: <Widget>[
      AppTextField(
        label: 'Dirección del proyecto',
        hint: 'https://abcd.example',
        controller: _controller,
        literal: true,
        locked: _checking,
        minLines: 1,
        maxLines: null,
        keyboardType: TextInputType.url,
        labelAction: AppFieldAction(
          label: 'Pegar',
          semanticLabel: 'Pegar en Dirección del proyecto',
          icon: AppIcons.clipboardPaste,
          onPressed: () => _controller.text = _example,
        ),
      ),
      AppSwitchTile(
        title: 'Comprobando',
        value: _checking,
        onChanged: (bool checking) => setState(() => _checking = checking),
      ),
      AppButton(
        label: _checking ? 'Comprobando…' : 'Comprobar y guardar',
        isLoading: _checking,
        expand: true,
        onPressed: () {},
      ),
    ],
  );
}
