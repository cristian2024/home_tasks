import 'package:flutter/widgets.dart';

/// Cuánto ha ampliado el texto el usuario en los ajustes del teléfono.
///
/// Con el texto grande ([isLarge]), lo que va en fila pasa a ir apilado: si
/// no, las columnas quedan tan estrechas que parten las palabras.
abstract final class AppTextScale {
  /// Desde esta ampliación, el texto se considera grande.
  static const double largeThreshold = 1.3;

  /// Tamaño con el que se mide: la ampliación de Android no es lineal, y este
  /// es el del texto normal.
  static const double _referenceSize = 16.0;

  static double of(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(_referenceSize) / _referenceSize;

  static bool isLarge(BuildContext context) => of(context) >= largeThreshold;
}
