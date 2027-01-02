import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

Widget host(Widget child, {ThemeData? theme, double textScale = 1}) =>
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Builder(
        builder: (BuildContext context) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(body: child),
        ),
      ),
    );

Widget gallery() => ListView(
  padding: const EdgeInsets.all(AppSpacing.md),
  children: <Widget>[
    const AppSectionHeader('Sección'),
    AppButton(label: 'Guardar', onPressed: () {}),
    AppButton(
      label: 'Secundario',
      icon: AppIcons.plus,
      variant: AppButtonVariant.secondary,
      onPressed: () {},
    ),
    AppButton(
      label: 'Borde',
      icon: AppIcons.download,
      variant: AppButtonVariant.outline,
      onPressed: () {},
    ),
    AppButton(label: 'Texto', variant: AppButtonVariant.text, onPressed: () {}),
    AppButton(
      label: 'Borrar tarea',
      icon: AppIcons.trash,
      variant: AppButtonVariant.dangerText,
      onPressed: () {},
    ),
    AppPickerField(
      label: 'Fecha',
      placeholder: 'Sin fecha',
      icon: AppIcons.calendar,
      onTap: () {},
    ),
    AppIconButton(icon: Icons.delete, tooltip: 'Eliminar', onPressed: () {}),
    AppIconButton(
      icon: AppIcons.plus,
      tooltip: 'Añadir',
      variant: AppIconButtonVariant.filled,
      onPressed: () {},
    ),
    const AppTextField(label: 'Nombre'),
    AppTextField(
      label: 'Dirección',
      helperText: 'Está en los ajustes del servidor.',
      literal: true,
      maxLines: null,
      minLines: 1,
      labelAction: AppFieldAction(
        label: 'Pegar',
        icon: AppIcons.clipboardPaste,
        onPressed: () {},
      ),
    ),
    const AppTextField(label: 'Clave', locked: true),
    AppNote(
      icon: AppIcons.triangleAlert,
      tone: AppNoteTone.warning,
      text: 'El servidor no acepta los datos guardados.',
      actionLabel: 'Revisar los datos',
      onAction: () {},
    ),
    AppStepsCard(
      icon: AppIcons.monitor,
      title: 'Primero, en un ordenador',
      steps: const <String>[
        'Crea el servidor.',
        'Pega en él el archivo de la guía.',
      ],
      actionLabel: 'Enviarme la guía',
      onAction: () {},
      secondaryLabel: 'Abrirla aquí',
      onSecondary: () {},
    ),
    AppCard(semanticLabel: 'Caja A', onTap: () {}, child: const Text('Caja A')),
    SizedBox(
      height: 240,
      child: AppShortcutGrid(
        children: <Widget>[
          AppShortcutTile(
            icon: AppIcons.scanLine,
            label: 'Objetos',
            onTap: () {},
          ),
          AppShortcutTile(
            label: 'Falló',
            error: true,
            tooltip: 'No se pudo iniciar',
            onTap: () {},
          ),
          AppShortcutTile(icon: AppIcons.plus, label: 'Añadir', onTap: () {}),
        ],
      ),
    ),
    AppSettingsSection(
      title: 'Ajustes',
      children: <Widget>[
        AppChoiceSelector<String>(
          label: 'Tema',
          icon: AppIcons.palette,
          options: const <AppChoice<String>>[
            AppChoice<String>(value: 'system', label: 'Sistema'),
            AppChoice<String>(value: 'light', label: 'Claro'),
            AppChoice<String>(value: 'dark', label: 'Oscuro'),
          ],
          selected: 'system',
          onChanged: (String _) {},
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
    AppFilterChips<String>(
      label: 'Categorías',
      options: const <AppChoice<String>>[
        AppChoice<String>(value: 'food', label: 'Comida'),
        AppChoice<String>(value: 'home', label: 'Hogar', icon: AppIcons.house),
      ],
      selected: const <String>{'food'},
      onChanged: (Set<String> _) {},
    ),
    AppCheckTile(
      title: 'Huevos',
      subtitle: '2 docenas',
      value: false,
      checkboxLabel: 'Marcar como comprado',
      onChanged: (bool _) {},
      onTap: () {},
      badges: const <Widget>[
        AppBadge(
          label: 'Inmediata',
          tone: AppBadgeTone.critical,
          icon: AppIcons.exclamation,
        ),
        AppBadge(label: 'Toca pronto', tone: AppBadgeTone.warning),
        AppBadge(label: 'Comida'),
        AppBadge(label: 'Nuevo', tone: AppBadgeTone.brand),
        AppBadge(label: 'Activo', tone: AppBadgeTone.success),
      ],
    ),
    AppCheckTile(
      title: 'Pan',
      value: true,
      checkboxLabel: 'Marcar como comprado',
      onChanged: (bool _) {},
    ),
    AppCheckTile(
      title: 'Revisar el extintor',
      subtitle: 'Cada 30 días · vuelve el 20 nov',
      value: false,
      checkboxLabel: 'Marcar «Revisar el extintor» como hecha',
      onChanged: (bool _) {},
      badges: const <Widget>[
        AppBadge(label: 'En espera', icon: AppIcons.hourglass),
      ],
    ),
    AppSwitchTile(
      title: 'Puede contener objetos',
      subtitle: 'Cajas, cajones, estantes…',
      value: false,
      onChanged: (bool _) {},
    ),
    AppSwitchTile(title: 'Activado', value: true, onChanged: (bool _) {}),
    AppQuantityStepper(
      value: 0,
      onChanged: (int _) {},
      semanticLabel: 'Cantidad',
      decreaseTooltip: 'Quitar una',
      increaseTooltip: 'Añadir una',
      format: (int count) => '$count pilas',
    ),
    const AppCodeView(
      caption: '2 034819 273650',
      child: SizedBox(width: AppCodeView.contentWidth, height: 93),
    ),
    AppModuleCard(
      icon: AppIcons.shoppingCart,
      title: 'Lista de compras',
      summary: '5 cosas por comprar',
      badges: const <Widget>[
        AppBadge(label: '2 urgentes', tone: AppBadgeTone.critical),
      ],
      onTap: () {},
    ),
    AppModuleCard(
      icon: AppIcons.scanLine,
      title: 'Seguimiento de Objetos',
      summary: '12 objetos registrados',
      actions: <Widget>[
        AppButton(label: 'Escanear', icon: AppIcons.scanLine, onPressed: () {}),
        AppButton(
          label: 'Ver objetos',
          variant: AppButtonVariant.secondary,
          onPressed: () {},
        ),
      ],
    ),
    AppSyncStatusCard(
      tone: AppSyncTone.idle,
      title: 'Sincronizado hace 5 min',
      details: const <String>['2 dispositivos a la vista'],
      actionLabel: 'Sincronizar ahora',
      onAction: () {},
    ),
    const AppSyncStatusCard(
      tone: AppSyncTone.error,
      title: 'No se pudo sincronizar',
      message: 'Revisa la WiFi.',
    ),
    AppConflictCard<String>(
      title: 'Etiqueta en dos objetos',
      message: 'La etiqueta NFC se asoció a la vez a dos objetos.',
      options: const <AppConflictOption<String>>[
        AppConflictOption<String>(
          value: 'a',
          label: 'Caja A',
          description: 'La etiqueta queda en «Caja A».',
        ),
        AppConflictOption<String>(value: 'b', label: 'Caja B'),
      ],
      applied: 'a',
      appliedLabel: 'Aplicada ahora',
      onSelected: (String _) {},
      keepLabel: 'Dejarlo así',
      onKeep: () {},
    ),
  ],
);
