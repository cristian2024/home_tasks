# Changelog

## 0.3.8 - 2027-01-02

### Añadido

- `AppNote` acepta un tono (`AppNoteTone.warning`) y una acción (`actionLabel`, `onAction`).
- `AppStepsCard`: los pasos numerados de algo que se hace fuera de la app, con una o dos acciones.
- `AppTextField.labelAction` (`AppFieldAction`): acción junto a la etiqueta, p. ej. «Pegar».
- `AppTextField.literal`, para direcciones y claves: quita los espacios y las correcciones del teclado.
- `AppTextField.locked`: muestra el valor sin dejar cambiarlo, con un candado y sin mover el campo.
- `AppButton.semanticLabel`: lo que se lee de un botón cuyo texto suelto no se entiende.
- Iconos `clipboardPaste`, `cloud`, `cloudOff`, `lock` y `monitor`.

### Cambiado

- `AppButton` con `isLoading` conserva su color si es `primary` o `danger`: el texto se puede leer mientras dura la espera.
- El icono de `AppNote` se alinea con la primera línea del texto.

### Corregido

- `AppSyncStatusCard` solo se anuncia cuando cambia de estado, no cada vez que se actualiza la hora.
- La ayuda de `AppTextField` se ve entera con el texto grande.

### Interno

- `dart format` en los archivos de esta versión.

## 0.3.7 - 2026-12-31

### Añadido

- `AppActionsTile`: fila con un nombre y varias acciones de icono, que pasan debajo con el texto grande.
- `AppTextScale`: cuánto ha ampliado el texto el usuario y si se considera grande.

### Corregido

- Con el texto grande, `AppModuleCard` apila sus acciones y `AppShortcutGrid` usa casillas más anchas con el título entero: ya no se parten las palabras.
- El ejemplo (`hint`) de `AppTextField` se ve entero con el texto grande.
- Los lectores de pantalla dicen una sola vez el nombre de `AppChoiceSelector` y el título a la vista de `showAppActionSheet`.
- `AppCheckTile` sin `semanticLabel` y la opción aplicada de `AppConflictCard` se anuncian como botones.
- El número de `AppCodeView` se lee como texto, no como un campo sin nombre.

### Interno

- `dart format` en los componentes de esta versión.

## 0.3.6 - 2026-12-31

### Añadido

- `AppTextField.suffixText`: unidad dentro del campo («cm»), siempre visible. Con `semanticLabel`, los lectores de pantalla la dicen con palabras («Alto, en centímetros»).
- `AppTextFieldState.focus()`: lleva el foco al campo y lo deja a la vista, p. ej. al primero con error al guardar.
- `AppSheetAction` acepta `subtitle` (ayuda debajo) y `opensScreen` (flecha al final), y `showAppActionSheet` muestra su nombre como título con `showLabel`.
- `AppChoice.semanticLabel`: lo que se lee de una opción abreviada («Mediano» para «M»).

### Cambiado

- Al abrir `showAppActionSheet`, el foco va a la primera acción.

### Corregido

- Los lectores de pantalla anuncian como botones las acciones de `showAppActionSheet`.

## 0.3.5 - 2026-12-31

### Añadido

- `AppQuantityStepper`: control − / valor / + para cambiar una cantidad entera sin abrir un formulario. No baja del mínimo y los lectores de pantalla lo ajustan y anuncian el valor nuevo.
- `AppSwitchTile`: fila con interruptor y ayuda opcional. Toda la fila responde y se lee como un solo control.
- `AppCodeView`: recuadro para mostrar en grande un código escaneable con su número debajo. Es oscuro sobre blanco en los dos temas y recibe el dibujo del código como `child`.
- `AppIcons`: `archive`, `beaker`, `maximize2`, `minus` y `ruler`.

## 0.3.4 - 2026-12-17

### Añadido

- `AppTextField` es un `FormField`: con `validator`, dentro de un `Form`, decide solo cuándo mostrar el error. Sin tocar no lo muestra; queda tocado al salir del campo (`validateOnExit`) o al validar el formulario, y desde entonces se revalida con cada cambio. `AppTextFieldState.revalidate()` sirve para un campo que depende de otro. `errorText` sigue mostrando un error externo y tiene prioridad. Sin `validator` se comporta como antes.
- `AppComposeBar` acepta `validator`: Enviar no envía con error, lo muestra y lo revalida con cada cambio hasta corregirlo. Tras un envío válido vuelve a «sin tocar».

### Interno

- `showAppDateSheet` valida su campo con el `validator` de `AppTextField` en lugar de llevar el estado a mano.

## 0.3.3 - 2026-12-12

### Corregido

- `showAppDateSheet`: el error de fecha no se queda a la vista con la fecha ya corregida. Un campo sin tocar no muestra error; desde que se pulsa Guardar o se sale del campo, se revalida con cada cambio, con la misma comprobación que Guardar.
- `showAppDateSheet`: escuchar la salida del campo no añade un destino de foco vacío. El lector de pantalla y el teclado solo se paran en el campo.

## 0.3.2 - 2026-11-17

### Añadido

- `AppFocusRing`: anillo de 2 en `border.focus` para el control con el foco del teclado, por fuera (`outside`) o por dentro (`inside`). `AppFocusRing.when` lo muestra según un valor propio, para filas con otros controles dentro.
- `AppSwipeToDelete`: fila que se borra deslizándola a la izquierda, con la zona «Borrar» de 120 sobre el fondo de peligro y sombra mientras se arrastra. No pide confirmación.
- `AppComposeBar<T>`: barra para crear elementos seguidos sobre el teclado, con Cerrar, Enviar, error y un chip de destino que despliega sus opciones sin cerrar el teclado.
- `AppPinnedPanel`: panel fijo bajo la barra superior que mide como mucho la mitad de la pantalla, con su propio desplazamiento y el pie siempre a la vista.
- `AppCheckTile.action` (`AppTileAction`): botón de icono de 48 al final de la fila, con el icono de 20 en `textTertiary`.
- `AppCheckTile.semanticLabel` y `semanticActions`: la fila se lee como un solo botón, con la casilla y la acción como destinos propios y acciones en el menú del lector de pantalla.
- `AppCheckTile.highlighted`: fondo de marca (p. ej. recién creada).
- `AppFilterChips.maxVisible` y `moreLabel`: muestra las primeras opciones y un chip «N más» que despliega el resto.
- `AppIconButton.iconColor`.
- Tokens `neutral550`, `borderBadgeDanger` y `borderBadgeWarning`.
- Iconos `AppIcons.send` y `AppIcons.chevronUp`.

### Cambiado

- `textTertiary` en claro pasa a `neutral550`: llega a 4,98:1 sobre el fondo de la pantalla.
- `AppBadge` crítica y de aviso llevan un borde de 1: en oscuro se separan del fondo; en claro el borde iguala el relleno.
- La opción elegida de `AppChoiceSelector` lleva un borde de 2 en `borderBrand`, además del fondo: ya no depende solo del color.
- `AppButton`, `AppIconButton`, los chips de `AppFilterChips`, las opciones de `AppChoiceSelector`, `AppCheckTile` y `AppSettingsTile` muestran el anillo de foco con el teclado o Switch Access.

### Interno

- El `host` de los tests hereda el tamaño de la pantalla.

## 0.3.1 - 2026-11-07

### Añadido

- `showAppActionSheet<T>` y `AppSheetAction<T>`: hoja inferior con acciones agrupadas, para el menú ⋮.
- `showAppDateSheet`, con `AppDateOption`, `AppDateSheetTexts` y `AppDateChoice`: elegir un día con accesos rápidos, escribiéndolo o con el calendario del sistema.
- `AppPickerField`: campo que abre un selector al tocarlo.
- `AppCheckTile.subtitleSemantics`: lo que leen los lectores de pantalla en lugar de la línea de datos (p. ej. la fecha completa).
- `AppTextField.focusNode`, `AppTextField.minLines` (con `1`, un campo de varias líneas empieza como uno de una) y `AppTextField.counterText` (texto del contador, p. ej. «84 de 100»).
- `AppButtonVariant.dangerText`: botón de texto en color de peligro.
- Token `bgBadgeNeutral` (`neutral100` en claro y `neutral800` en oscuro).
- Iconos `AppIcons.calendar` y `AppIcons.listChecks`.

### Cambiado

- `AppBadge` neutro usa `bgBadgeNeutral`. Se ve igual que antes.
- `AppCheckTile` hecha usa el color secundario en el título tachado. El terciario no llegaba a 4,5:1 en claro.
- `AppFilterChips` mide 36 de alto, como en el diseño, y separa las filas 12 en lugar de 8: las áreas táctiles de 48 ya no se solapan.
- `AppTextField` y `AppPickerField` muestran el error con un icono además del texto en rojo.

### Corregido

- `AppCard` pulsable es un solo control para los lectores de pantalla: la etiqueta y la pulsación quedaban en nodos distintos.
- `AppModuleCard` pulsable se anuncia con su título, su resumen y sus etiquetas; antes solo con el título.
- `AppSectionHeader` con acción ya no parte las palabras del título con el texto grande: la acción pasa debajo.

## 0.3.0 - 2026-11-05

### Añadido

- `AppIcons`: iconos lineales de Lucide 1.69.0, incluidos en el paquete con su licencia.
- `registerDesignSystemLicenses`: añade las licencias de Inter y Lucide a la lista de la app.
- `AppButtonSize`: tamaños de 36, 40 y 48 de alto; el texto y los márgenes cambian con ellos.
- `AppButtonVariant.danger` y `dangerOutline`.
- `AppTouchTarget`: da 48 de área táctil y semántica a un control más pequeño, sin ocupar más sitio.
- `AppTopBar`: barra superior de 64 de alto, con el título pegado a la flecha.
- `AppFooterActions`, `AppNote`, `AppCameraFrame` y `showAppBottomSheet`.
- `AppIconButtonVariant.subtle` y `primary`.
- `AppTextField.prefixIcon`.
- `AppChoiceSelector.showLabel` y `wrapLabels`, y `AppChoiceSegment.borderRadius`.
- `AppDialogOption.primary`.
- `AppSettingsTile.compact` y `AppSectionHeader.compact`.
- `AppSizes.controlCompact` y `topBarHeight`.

### Cambiado

- **Incompatible:** `AppShortcutGrid` calcula las columnas según el ancho, a razón de 114 por casilla y con un mínimo de 2. `compactBreakpoint`, `compactColumns` y `maxTileWidth` pasan a ser `minColumns` y `minTileWidth`, y `columnsFor` recibe el ancho sin márgenes.
- **Incompatible:** `AppTextField` muestra la etiqueta encima del campo, mide 48 de alto y solo enseña el contador a partir del 80 % de `maxLength`. Con varias líneas empieza con dos y crece. Quien busque en tests un campo por su etiqueta debe usar `find.widgetWithText(AppTextField, …)`.
- **Incompatible:** `showAppChoiceDialog` apila las opciones a todo el ancho, con cancelar al final, y la destructiva lleva borde.
- `AppButton` mide 48 con `label-l`, y 36 si es solo texto; ya no ocupa 48 de alto en todos los tamaños.
- `AppChoiceSelector` mide 44 de alto, con 48 de área táctil. `AppFilterChips` mide 36, con borde de marca en la opción activa.
- `AppCheckTile` lleva la casilla de 24 alineada con el margen.
- Temas: filas de lista, diálogos (ancho 342, radio 24, velo `bgScrim`), hojas (fondo `bgSurfaceRaised`), barra superior y campos con los valores del diseño.
- `AppIconButton` estándar usa `textPrimary`.
- `AppSettingsTile` desactivada mantiene legible el subtítulo.
- `AppSyncStatusCard` sin hogar muestra el icono de casa.
- `AppConflictCard` deja la etiqueta en una línea si cabe junto al badge.

## 0.2.1 - 2026-11-04

### Añadido

- `AppChoiceSelector.padding`, para usarlo suelto en una pantalla sin margen propio.
- `AppChoiceSegment.showIcon`.

### Cambiado

- `AppChoiceSelector` quita el icono o la marca de las opciones cuando no caben, antes de apilarlas. Así caben cuatro opciones cortas en una fila.

## 0.2.0 - 2026-11-03

### Añadido

- Todos los tokens del sistema de diseño de Figma, se usen o no:
  - `AppColors` con la paleta completa.
  - `AppThemeColors`: extensión del tema con los 49 colores semánticos de claro y oscuro, incluidos éxito, información, hover y pressed.
  - `AppSpacing.s0`…`s1600`, con `xs`…`xl` como nombres cortos.
  - `AppRadii.none`, `extraSmall`, `extraLarge` y `full`.
  - `AppSizes`: controles, iconos, `touchTarget` y trazos.
  - `AppLayout`: márgenes, retículas, puntos de corte y anchos de referencia.
  - `AppTypography`: familia, tamaños, alturas de línea y los estilos `web*` y `mobile*`.
  - `AppElevation`: las sombras de claro y oscuro.
- La fuente Inter, incluida en el paquete con los pesos 400, 500, 600 y 700. Quien depende del paquete no tiene que declararla.
- `AppModuleCard`: tarjeta de un módulo en el inicio, con icono, título, resumen, etiquetas y acciones.
- `AppIconBox`: icono en un recuadro de 56.
- `AppButtonVariant.outline`: botón solo con borde.
- `AppBadgeTone.brand` y `AppBadgeTone.success`.
- `AppSettingsTile.destructive`, para acciones peligrosas como «Salir del hogar».
- `AppChoiceSegment`: cada opción de `AppChoiceSelector`.

### Cambiado

- `AppTheme` usa la paleta morada y los neutros del sistema de diseño de Figma, con un `ColorScheme` explícito en claro y en oscuro. Los avisos son ámbar.
- El `textTheme` usa Inter y los estilos `mobile*`: el título de la barra superior pasa de 22 a 18, los títulos de 16 con peso 600 y los interlineados los del sistema de diseño.
- `AppButtonVariant.secondary` pasa a ser un botón relleno suave de marca. Para seguir mostrando solo el borde, usa `outline`.
- `AppChoiceSelector` pasa a ser un control segmentado en lugar de `ChoiceChip`. Si las opciones no caben, se apilan.
- `AppBadge` pasa a forma de píldora y usa los colores semánticos de cada tono.
- `AppSettingsSection` usa radio de 12, y `AppSettingsTile` una flecha más pequeña y discreta y el tono de texto desactivado.
- `AppSectionHeader` pasa a 14 en color secundario.
- `AppStatusView` muestra el icono en un círculo de marca y un título de 18.
- `AppShortcutTile` usa `AppIconBox`, y su título pasa a peso 500.
- `AppSyncStatusCard` usa los colores semánticos, y su acción va a todo el ancho y sin icono.
- `AppConflictCard` marca la opción aplicada con una fila de marca y muestra las demás como botones con borde.
- Los `SnackBar` son flotantes, sobre la superficie elevada y con borde.
- Los botones pasan a radio de 8, las tarjetas a un borde sin elevación, los campos de texto a fondo de superficie y la barra superior al color del fondo de la pantalla.

### Eliminado

- **Incompatible:** `AppShortcutTile.iconBoxSize`. Usa `AppIconBox.size`.
- **Incompatible:** `AppColors.primary`, `primaryDark`, `secondary`, `backgroundLight`, `backgroundDark`, `surfaceLight`, `surfaceDark` y `error`. Ahora `AppColors` tiene los primitivos de Figma (`violet700`, `neutral50`…). Usa los colores de `Theme.of(context).colorScheme`.

### Interno

- Tests de contraste y opacidad de los colores de ambos temas, y de la carga de la fuente con el texto al 200 %. La galería muestra los colores nuevos y el README los describe.

## 0.1.4 - 2026-10-31

### Añadido

- `AppSyncStatusCard`: tarjeta con el estado de una sincronización (`AppSyncTone`: `off`, `idle`, `syncing`, `error`), detalles en líneas, mensaje de error y una acción que se desactiva con indicador mientras sincroniza. El título se anuncia a los lectores de pantalla cuando cambia.
- `AppConflictCard<T>` con `AppConflictOption<T>`: conflicto entre dispositivos con sus opciones. Marca la opción que ya rige, avisa de la elegida y, con `keepLabel`, confirma la actual. Con `busy` no responde.
- La galería del ejemplo los muestra en la sección «Sincronización».

## 0.1.3 - 2026-10-29

### Añadido

- `showAppChoiceDialog<T>` con `AppDialogOption<T>`: diálogo que pregunta entre varias acciones además de cancelar (p. ej. «Sacar el contenido» o «Borrar todo»). Devuelve el valor elegido o `null` si se cancela. Las opciones `destructive` usan el color de error.
- La galería del ejemplo lo muestra en la sección «Diálogos».
- README del paquete y de la galería: tokens, componentes, diálogos y accesibilidad.

## 0.1.2 - 2026-10-28

### Añadido

- `AppFilterChips<T>`: elegir varias opciones a la vez (p. ej. filtrar por categorías), con la etiqueta visible u oculta (`showLabel`). Los lectores de pantalla anuncian la etiqueta.
- `AppBadge`: etiqueta corta con tono `critical`, `warning` o `neutral`, con colores del tema e icono opcional.
- `AppCheckTile`: fila que se marca como hecha con su casilla (con etiqueta para lectores de pantalla), tacha el título al marcarla y muestra badges bajo el subtítulo.
- La galería del ejemplo muestra los nuevos componentes en la sección «Listas».

### Interno

- Tipos explícitos en la app de ejemplo (`always_specify_types`).

## 0.1.1 - 2026-10-26

### Añadido

- `AppShortcutTile`: acceso rápido con un icono destacado y el título debajo (máximo dos líneas), con estado de error, tooltip opcional e icono genérico si no recibe uno.
- `AppShortcutGrid`: grilla desplazable de accesos rápidos con 4 columnas en móvil y más en pantallas anchas (`columnsFor`).

### Interno

- Tipos explícitos en todo el paquete (`always_specify_types`).

## 0.1.0 - 2026-10-22

Primera versión con CHANGELOG. Incluye lo hecho hasta esa fecha:

### Añadido

- Tokens (`AppColors`, `AppSpacing`, `AppRadii`, `AppSizes`) y temas claro y oscuro (`AppTheme`).
- Componentes accesibles: `AppButton`, `AppIconButton`, `AppCard`, `AppTextField`, `AppStatusView`, `AppLoadingView`, `AppSectionHeader`, `AppSettingsSection`, `AppSettingsTile`, `AppChoiceSelector` y `showAppConfirmDialog`.
