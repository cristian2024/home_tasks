import 'package:core_utils/core_utils.dart';

/// Ids con forma de UUID v4 y siempre en el mismo orden: el primero acaba en
/// 1, el segundo en 2… Dos ejecuciones iguales dan los mismos ids.
class SequentialIdGenerator implements IdGenerator {
  static const String _prefix = '00000000-0000-4000-8000-';
  static const int _digits = 12;

  int _last = 0;

  @override
  String newId() {
    _last++;
    return '$_prefix${_last.toString().padLeft(_digits, '0')}';
  }
}
