import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/app_icons.dart';
import '../tokens/app_sizes.dart';
import '../tokens/app_radii.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_text_scale.dart';
import '../tokens/app_theme_colors.dart';
import 'app_button.dart';
import 'field_error.dart';

/// Acción junto a la etiqueta de un [AppTextField], p. ej. «Pegar».
class AppFieldAction {
  const AppFieldAction({
    required this.label,
    required this.onPressed,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final IconData? icon;

  /// Lo que leen los lectores de pantalla, con el campo al que afecta («Pegar
  /// en Dirección»). Sin él, [label].
  final String? semanticLabel;
  final VoidCallback? onPressed;
}

/// Campo de texto con etiqueta obligatoria, visible encima del campo y leída
/// por los lectores de pantalla.
///
/// Con [maxLength], el contador aparece solo al acercarse al límite
/// ([counterThreshold]), con el texto de [counterText] («84 de 100»). Con más
/// de una línea, el campo empieza con [minLines] (por defecto
/// [multilineMinLines]) y crece hasta [maxLines].
///
/// **Validación.** Es un [FormField]: dentro de un [Form], `validate()` del
/// formulario lo valida con [validator]. El propio campo decide cuándo mostrar
/// el error, para que todos los formularios se comporten igual:
/// - Sin tocar, no muestra error mientras se escribe.
/// - Queda tocado al salir de él (si [validateOnExit]) o al validar el
///   formulario, p. ej. al pulsar Guardar.
/// - Desde entonces se revalida con cada cambio: el error aparece o se va al
///   momento.
///
/// Si su validez depende de otro campo, quien lo usa llama a
/// [AppTextFieldState.revalidate] (con una `GlobalKey<AppTextFieldState>`)
/// cuando ese otro cambia. [errorText] muestra un error que no sale de
/// [validator] (p. ej. el que devuelve el guardado) y tiene prioridad.
///
/// **Datos que se copian.** Para una dirección o una clave, [literal] quita
/// los espacios y las correcciones del teclado, [labelAction] ofrece «Pegar»,
/// y con `maxLines: null` y `minLines: 1` el campo crece hasta mostrar el
/// valor entero. Con [locked] se puede repasar, pero no cambiar.
class AppTextField extends FormField<String> {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.focusNode,
    this.hint,
    this.errorText,
    this.helperText,
    this.prefixIcon,
    this.suffixText,
    this.semanticLabel,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.minLines,
    this.maxLength,
    this.counterText,
    super.enabled = true,
    this.autofocus = false,
    super.validator,
    this.validateOnExit = true,
    this.labelAction,
    this.literal = false,
    this.locked = false,
  }) : super(autovalidateMode: AutovalidateMode.disabled, builder: _build);

  /// Parte de [maxLength] a partir de la cual se muestra el contador.
  static const double counterThreshold = 0.8;
  static const int multilineMinLines = 2;

  /// Líneas que puede ocupar [hint] con el texto grande.
  static const int largeHintLines = 3;

  /// Líneas que puede ocupar [helperText].
  static const int helperLines = 3;
  static const int largeHelperLines = 6;

  final String label;
  final TextEditingController? controller;

  /// Para llevar el foco al campo, p. ej. al campo con error al guardar.
  final FocusNode? focusNode;
  final String? hint;

  /// Error que no sale de [validator] (p. ej. el que devuelve el guardado).
  /// Tiene prioridad sobre el de [validator].
  final String? errorText;
  final String? helperText;
  final IconData? prefixIcon;

  /// Unidad dentro del campo, siempre visible (p. ej. «cm»). Los lectores de
  /// pantalla no la leen: va en [semanticLabel].
  final String? suffixText;

  /// Lo que leen los lectores de pantalla en lugar de [label] (p. ej. «Alto, en
  /// centímetros»).
  final String? semanticLabel;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLines;

  /// Líneas con las que empieza un campo de varias líneas. Con `1`, el campo
  /// mide como uno de una línea y crece al escribir.
  final int? minLines;
  final int? maxLength;

  /// Texto del contador a partir de lo escrito y el máximo. Sin él, `84/100`.
  final String Function(int current, int max)? counterText;
  final bool autofocus;

  /// Si salir del campo lo valida. Con `false`, solo lo marca como tocado
  /// validar el formulario (p. ej. un campo que se cierra al salir de él).
  final bool validateOnExit;

  /// Acción a la derecha de la etiqueta. Con el texto grande, debajo de ella.
  final AppFieldAction? labelAction;

  /// Lo escrito es un dato exacto (una dirección, una clave): sin espacios ni
  /// saltos de línea, mayúsculas automáticas, correcciones ni sugerencias.
  final bool literal;

  /// Muestra el valor sin dejar cambiarlo, p. ej. mientras se comprueba. Los
  /// lectores de pantalla lo anuncian como de solo lectura. Un candado
  /// sustituye a [labelAction] y ocupa lo mismo: el campo no se mueve.
  final bool locked;

  static Widget _build(FormFieldState<String> field) =>
      (field as AppTextFieldState)._buildField();

  @override
  AppTextFieldState createState() => AppTextFieldState();
}

/// Estado de [AppTextField]. Con una `GlobalKey<AppTextFieldState>`, quien usa
/// el campo puede pedir [revalidate] cuando cambia otro del que depende.
class AppTextFieldState extends FormFieldState<String> {
  TextEditingController? _ownController;
  FocusNode? _ownFocusNode;
  bool _touched = false;

  @override
  AppTextField get widget => super.widget as AppTextField;

  TextEditingController get _controller =>
      widget.controller ?? (_ownController ??= TextEditingController());

  FocusNode get _focusNode =>
      widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  /// Si ya muestra su validación: desde que se salió de él o se validó el
  /// formulario.
  bool get isTouched => _touched;

  @override
  void initState() {
    super.initState();
    setValue(_controller.text);
    _controller.addListener(_onControllerChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(
        _onControllerChanged,
      );
      _controller.addListener(_onControllerChanged);
      setValue(_controller.text);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(_onFocusChanged);
      _focusNode.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _focusNode.removeListener(_onFocusChanged);
    _ownController?.dispose();
    _ownFocusNode?.dispose();
    super.dispose();
  }

  /// Lo valida y lo marca como tocado. Es lo que hace `validate()` del [Form].
  @override
  bool validate() {
    _touched = true;
    return super.validate();
  }

  /// Vuelve a validarlo solo si ya está tocado. Para un campo cuya validez
  /// depende de otro, cuando ese otro cambia.
  void revalidate() {
    if (_touched) {
      validate();
    }
  }

  /// Lleva el foco al campo y lo deja a la vista, p. ej. al primero con error
  /// al guardar.
  void focus() {
    _focusNode.requestFocus();
    unawaited(Scrollable.ensureVisible(context, alignment: 0.5));
  }

  /// Lo devuelve a «sin tocar», sin error y con el texto vacío.
  @override
  void reset() {
    _touched = false;
    _controller.clear();
    super.reset();
    setValue(_controller.text);
  }

  void _onControllerChanged() {
    final String text = _controller.text;
    if (text != value) {
      didChange(text);
      revalidate();
    }
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus && widget.validateOnExit && mounted) {
      validate();
    }
  }

  Widget? _counter(
    BuildContext context, {
    required int currentLength,
    required bool isFocused,
    required int? maxLength,
  }) {
    if (maxLength == null ||
        currentLength < maxLength * AppTextField.counterThreshold) {
      return null;
    }
    final String Function(int current, int max)? counterText =
        widget.counterText;
    return Text(
      counterText == null
          ? '$currentLength/$maxLength'
          : counterText(currentLength, maxLength),
    );
  }

  Widget _buildField() {
    final AppTextField field = widget;
    final ThemeData theme = Theme.of(context);
    final AppThemeColors colors = AppThemeColors.of(context);
    final IconData? prefixIcon = field.prefixIcon;
    final String? suffixText = field.suffixText;
    final String? shownError = field.errorText ?? errorText;
    final bool literal = field.literal;
    final bool locked = field.locked;
    final OutlineInputBorder? lockedBorder = locked
        ? OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadii.small),
            borderSide: BorderSide(color: colors.borderDefault),
            gapPadding: AppSpacing.s0,
          )
        : null;
    final bool multiline = field.maxLines != 1;
    final int? minLines = multiline
        ? field.minLines ?? AppTextField.multilineMinLines
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _FieldLabel(
          label: field.label,
          action: field.labelAction,
          locked: locked,
        ),
        const SizedBox(height: AppSpacing.s150),
        Semantics(
          label: field.semanticLabel ?? field.label,
          child: TextField(
            controller: _controller,
            focusNode: _focusNode,
            onChanged: field.onChanged,
            onSubmitted: field.onSubmitted,
            readOnly: locked,
            style: locked
                ? theme.textTheme.bodyLarge?.copyWith(
                    color: colors.textSecondary,
                  )
                : null,
            autocorrect: !literal,
            enableSuggestions: !literal,
            inputFormatters: literal
                ? <TextInputFormatter>[
                    FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  ]
                : null,
            keyboardType: field.keyboardType,
            textInputAction: field.textInputAction,
            minLines: minLines,
            maxLines: field.maxLines,
            maxLength: field.maxLength,
            buildCounter: _counter,
            enabled: field.enabled,
            autofocus: field.autofocus,
            decoration: InputDecoration(
              hintText: field.hint,
              // Con el texto grande, el ejemplo no cabe en una línea.
              hintMaxLines: AppTextScale.isLarge(context)
                  ? AppTextField.largeHintLines
                  : null,
              error: shownError == null ? null : FieldError(shownError),
              helperText: field.helperText,
              helperMaxLines: AppTextScale.isLarge(context)
                  ? AppTextField.largeHelperLines
                  : AppTextField.helperLines,
              fillColor: locked ? colors.bgSurfaceSunken : null,
              enabledBorder: lockedBorder,
              errorMaxLines: 3,
              prefixIcon: prefixIcon == null
                  ? null
                  : Icon(prefixIcon, color: colors.textTertiary),
              prefixIconConstraints: const BoxConstraints(
                minWidth: AppSizes.minTouchTarget,
              ),
              suffixIcon: suffixText == null
                  ? null
                  : ExcludeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.s300,
                        ),
                        child: Text(
                          suffixText,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ),
              suffixIconConstraints: const BoxConstraints(),
              contentPadding: EdgeInsets.symmetric(
                horizontal: AppSpacing.s300,
                vertical: (minLines ?? 1) > 1 ? AppSpacing.md : AppSpacing.s300,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Etiqueta de un [AppTextField] con su acción o, bloqueado, un candado.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.label,
    required this.action,
    required this.locked,
  });

  final String label;
  final AppFieldAction? action;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final AppThemeColors colors = AppThemeColors.of(context);
    final AppFieldAction? action = this.action;
    // La lee el propio campo.
    final Widget text = ExcludeSemantics(
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(color: colors.textPrimary),
      ),
    );
    if (action == null && !locked) {
      return text;
    }
    final Widget? button = action == null
        ? null
        : AppButton(
            label: action.label,
            semanticLabel: action.semanticLabel,
            icon: action.icon,
            variant: AppButtonVariant.text,
            onPressed: action.onPressed,
          );
    final bool largeText = AppTextScale.isLarge(context);
    final Widget trailing = !locked
        ? button!
        : Stack(
            alignment: largeText
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.centerEnd,
            children: <Widget>[
              // Reserva el sitio de la acción para que el campo no se mueva.
              if (button != null)
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: button,
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: ExcludeSemantics(
                  child: Icon(
                    AppIcons.lock,
                    size: AppSizes.iconCompact,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          );
    if (largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[text, trailing],
      );
    }
    return Row(
      children: <Widget>[
        Expanded(child: text),
        trailing,
      ],
    );
  }
}
