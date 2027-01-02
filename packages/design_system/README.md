# design_system

Sistema de diseño de la app: tokens, temas claro y oscuro y componentes accesibles. Solo depende de Flutter y de `core_ui`, que aporta los textos comunes («Cancelar», «Confirmar»…).

Los componentes no conocen la app: reciben todo por parámetros y devuelven resultados con callbacks o con el valor del diálogo. La navegación, los cubits y los snackbars los pone la pantalla que los usa.

## Contenido

**Tokens y tema**
Replican el sistema de diseño de Figma.
- `AppColors`: colores primitivos.
- `AppThemeColors`: colores semánticos de cada tema, con lo que `ColorScheme` no cubre (éxito, información, hover, pressed). Se leen con `AppThemeColors.of(context)`.
- `AppSpacing` (`s0`…`s1600`, y `xs`…`xl` como nombres cortos), `AppRadii`, `AppSizes` (`minTouchTarget` de 48) y `AppLayout`.
- `AppTypography` (estilos `web*` y `mobile*`) y `AppElevation`.
- `AppTheme.light` y `AppTheme.dark`, con los `SnackBar` en la superficie elevada, flotantes y con borde. Los componentes y las pantallas leen los colores del tema, nunca `AppColors`, y los textos de `textTheme`, que usa los estilos `mobile*`.

**Fuente**
El paquete incluye Inter 4.1 (pesos 400, 500, 600 y 700, bajo la licencia de `assets/fonts/OFL.txt`). Quien depende del paquete la recibe sin declarar nada. Un `TextStyle` propio debe indicar `package: AppTypography.fontPackage`; sin eso, Flutter no la encuentra y usa la del sistema.

También incluye los iconos de Lucide 1.69.0 (`assets/fonts/Lucide.ttf`, bajo la licencia ISC y MIT de `assets/fonts/LICENSE-Lucide.txt`). Se usan con `AppIcons`, nunca con `Icons`. Quien publica una app llama a `registerDesignSystemLicenses()` al arrancar para incluir ambas licencias.

Algunos nombres no coinciden con Figma y están documentados en cada clase: `radius/sm` es `AppRadii.extraSmall`, y `size/icon-md` es `AppSizes.iconCompact`.

**Componentes**

| Componente | Para qué |
| :--- | :--- |
| `AppButton` | Botón `primary`, `secondary` (relleno suave), `outline`, `text`, `danger`, `dangerOutline` o `dangerText` (`AppButtonVariant`), de 36, 40 o 48 de alto (`AppButtonSize`), con icono opcional. Con `isLoading` no responde, pero conserva su texto y, si va relleno, su color. |
| `AppTouchTarget` | Da 48 de área táctil y semántica a un control más pequeño, sin ocupar más sitio. |
| `AppFocusRing` | Anillo de foco para el teclado o Switch Access, por fuera de los rellenos y por dentro de las filas. Los componentes ya lo llevan; sirve para los controles propios. `AppFocusRing.when` lo muestra según un valor (p. ej. el `onFocusChange` de un `InkWell`). |
| `AppTopBar` | Barra superior de las pantallas. Usarla en lugar de `AppBar`. |
| `AppFooterActions` | Acciones fijas al pie de una pantalla. |
| `AppNote` | Nota destacada con icono: un dato o, con `AppNoteTone.warning`, un aviso. Con `actionLabel` lleva un botón para resolverlo. |
| `AppStepsCard` | Pasos numerados de algo que se hace fuera de la app, con una acción principal y otra opcional. |
| `AppCameraFrame` | Panel oscuro con guía para la vista previa de una cámara. |
| `showAppBottomSheet` | Hoja inferior que mide lo que su contenido. |
| `showAppActionSheet<T>` | Hoja inferior con acciones agrupadas (`AppSheetAction<T>`, con `destructive`, ayuda en `subtitle` y flecha con `opensScreen`), p. ej. el menú ⋮. Con `showLabel` lleva título. Devuelve la elegida. |
| `showAppDateSheet` | Hoja para elegir un día: accesos rápidos (`AppDateOption`), campo en el formato del idioma y calendario del sistema. Devuelve `AppDateChoice`, sin fecha si se quita. El error de fecha sale al guardar o al salir del campo y desde ahí se actualiza al escribir. |
| `AppIconButton` | Botón de icono con `tooltip` obligatorio. |
| `AppTextField` | Campo de texto con la etiqueta encima, error, icono y unidad (`suffixText`) opcionales. `semanticLabel` cambia lo que se lee de la etiqueta y `AppTextFieldState.focus()` lleva el foco al campo. Para datos que se copian: `labelAction` pone «Pegar» junto a la etiqueta, `literal` quita los espacios y las correcciones, y `locked` lo deja de solo lectura sin moverlo. El contador aparece cerca del límite, con el texto de `counterText`. Con `minLines: 1`, un campo de varias líneas empieza en una y crece. Es un `FormField`: con `validator` dentro de un `Form`, no muestra error hasta que se sale del campo o se valida el formulario, y desde entonces lo revalida con cada cambio. |
| `AppPickerField` | Campo que no se escribe: muestra un valor y abre un selector al tocarlo (p. ej. la fecha). Se anuncia como botón. |
| `AppCard` | Tarjeta, pulsable si recibe `onTap` (con `semanticLabel`). |
| `AppIconBox` | Icono en un recuadro de 56, de marca o de error. |
| `AppModuleCard` | Tarjeta de un módulo en el inicio: icono, título, resumen, etiquetas y acciones. Pulsable con `onTap`, o con acciones, pero no ambas. |
| `AppSectionHeader` | Título de sección con acción opcional a la derecha, que pasa debajo si no cabe. |
| `AppStatusView`, `AppLoadingView` | Estados vacío, de error y de carga. El icono va en un círculo de marca. |
| `AppShortcutTile`, `AppShortcutGrid` | Accesos rápidos en una grilla con tantas columnas como quepan (`columnsFor`). |
| `AppSettingsSection`, `AppSettingsTile`, `AppChoiceSelector<T>` | Pantallas de configuración (`destructive` para acciones peligrosas) y elección entre pocas opciones con un control segmentado (`AppChoiceSegment`), que quita la marca y luego apila las opciones si no caben. `AppChoice.semanticLabel` dice completa una opción abreviada. `padding: EdgeInsets.zero` para usarlo suelto en una pantalla. |
| `AppFilterChips<T>` | Elegir varias opciones a la vez (filtros). Con `maxVisible` y `moreLabel`, muestra las primeras y un chip «N más». |
| `AppPinnedPanel` | Panel fijo bajo la barra superior (p. ej. filtros): como mucho la mitad de la pantalla, con su propio desplazamiento y el `footer` siempre a la vista. |
| `AppBadge` | Etiqueta corta con tono `critical`, `warning`, `neutral`, `brand` o `success`. |
| `AppCheckTile` | Fila que se marca como hecha con su casilla, con una línea de datos y etiquetas. Hecha, el título se tacha en color secundario. Con `action` (`AppTileAction`) termina en un botón de icono discreto (p. ej. el lápiz); con `semanticLabel` se lee como un solo botón, y `semanticActions` añade acciones al menú del lector (p. ej. «Borrar»). `highlighted` la resalta. |
| `AppActionsTile` | Fila con un nombre y varias acciones de icono (p. ej. ordenar, renombrar y borrar). Con el texto grande, las acciones pasan debajo del nombre. |
| `AppSwitchTile` | Fila que activa o desactiva algo, con ayuda opcional. Toda la fila responde y se lee como un solo interruptor. |
| `AppQuantityStepper` | Cantidad entera que se cambia con − y +. `format` escribe el valor con su unidad y `semanticFormat`, lo que leen los lectores de pantalla. Avisa en cada toque: quien lo usa decide cuándo guardar. |
| `AppCodeView` | Recuadro de 280 para un código escaneable y su número, oscuro sobre blanco en los dos temas. El dibujo se pasa como `child` y ocupa `contentWidth`. |
| `AppSwipeToDelete` | Fila que se borra deslizándola a la izquierda, sin confirmación: quien la usa ofrece «Deshacer» y deja la acción de borrar también en la fila. |
| `AppComposeBar<T>` | Barra para crear elementos seguidos sobre el teclado: Intro o Enviar crean y el foco se queda en el campo. El chip de destino despliega sus opciones sin cerrar el teclado. Con `validator`, no envía con error y lo revalida con cada cambio hasta corregirlo. |
| `AppSyncStatusCard` | Estado de una sincronización (`AppSyncTone`: `off`, `idle`, `syncing`, `error`), con detalles, mensaje de error y acción. Se anuncia al cambiar de estado, no cuando solo cambia el título. |
| `AppConflictCard<T>` | Conflicto entre dispositivos con sus opciones (`AppConflictOption<T>`): marca la que ya rige (`applied`) con una fila de marca y su etiqueta, avisa de la elegida (`onSelected`) y confirma la actual (`keepLabel`, `onKeep`). |

**Diálogos**
- `showAppConfirmDialog`: sí o no. Devuelve `true` solo si se confirma.
- `showAppChoiceDialog<T>`: varias acciones además de cancelar (`AppDialogOption<T>`, con `destructive` para las peligrosas). Devuelve el valor elegido o `null`.

```dart
final String? choice = await showAppChoiceDialog<String>(
  context,
  title: '¿Borrar «Caja»?',
  message: 'Contiene 3 objetos.',
  options: const <AppDialogOption<String>>[
    AppDialogOption<String>(value: 'move', label: 'Sacar el contenido'),
    AppDialogOption<String>(value: 'all', label: 'Borrar todo', destructive: true),
  ],
);
```

## Accesibilidad

Todo componente interactivo tiene etiqueta para lectores de pantalla (`Semantics` o `tooltip`), un área táctil mínima de 48, anillo de foco con el teclado y admite texto ampliado sin desbordar. Los tests lo comprueban con las guías de accesibilidad de Flutter.

Lo que va en fila puede partir las palabras cuando el usuario amplía el texto. `AppTextScale.isLarge(context)` dice si es el caso, para apilarlo.

## Galería

`example/` muestra todos los componentes con cambio de idioma, tema y escala de texto:

```sh
cd packages/design_system/example
flutter run
```
