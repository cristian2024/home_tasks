import 'dart:math';

import 'package:ean13/ean13.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

/// Saca un número al azar para etiquetar un objeto que no tiene código. Sirve
/// a la vez para un QR y para un código de barras: si ya está asociado como
/// cualquiera de los dos, saca otro sin avisar.
class GenerateItemCode {
  const GenerateItemCode(this._repository, this._random);

  final HouseholdItemRepository _repository;
  final Random _random;

  Future<Ean13> call() async {
    Ean13 code;
    do {
      code = Ean13.generate(random: _random);
    } while (await _isBound(code.digits, IdentifierType.qr) || await _isBound(code.digits, IdentifierType.barcode));
    return code;
  }

  Future<bool> _isBound(String digits, IdentifierType type) async =>
      await _repository.findIdentifier(digits, type) != null;
}
