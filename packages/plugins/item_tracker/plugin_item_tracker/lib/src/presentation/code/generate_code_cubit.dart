import 'package:bloc/bloc.dart';
import 'package:ean13/ean13.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/bind_identifier.dart';
import '../../domain/use_cases/create_item.dart';
import '../../domain/use_cases/generate_item_code.dart';
import 'item_code.dart';

/// En qué formato se genera el código.
enum CodeFormat {
  qr(<IdentifierType>[IdentifierType.qr]),
  barcode(<IdentifierType>[IdentifierType.barcode]),

  /// Dos identificadores con el mismo número.
  both(<IdentifierType>[IdentifierType.qr, IdentifierType.barcode]);

  const CodeFormat(this.types);

  final List<IdentifierType> types;
}

enum GenerateCodeStatus { editing, saving, saved }

class GenerateCodeState extends Equatable {
  const GenerateCodeState({
    this.number,
    this.format = CodeFormat.qr,
    this.status = GenerateCodeStatus.editing,
    this.error,
  });

  /// `null` mientras se busca uno libre.
  final Ean13? number;
  final CodeFormat format;
  final GenerateCodeStatus status;

  /// Por qué no se guardó, o `null`.
  final Object? error;

  /// Los identificadores que se guardarán.
  List<IdentifierInput> get identifiers => <IdentifierInput>[
        if (number case final Ean13 number?)
          for (final IdentifierType type in format.types) (rawValue: number.digits, type: type),
      ];

  List<ItemCode> get codes => <ItemCode>[
        for (final (:String rawValue, :IdentifierType type) in identifiers)
          ?ItemCode.of(rawValue: rawValue, type: type),
      ];

  GenerateCodeState copyWith({
    Ean13? number,
    CodeFormat? format,
    GenerateCodeStatus? status,
    Object? Function()? error,
  }) =>
      GenerateCodeState(
        number: number ?? this.number,
        format: format ?? this.format,
        status: status ?? this.status,
        error: error == null ? this.error : error(),
      );

  @override
  List<Object?> get props => <Object?>[number, format, status, error];
}

/// Genera un código y lo asocia al objeto [itemId]. Sin objeto (aún se está
/// creando), solo lo elige: lo asocia quien lo pidió.
class GenerateCodeCubit extends Cubit<GenerateCodeState> {
  GenerateCodeCubit({required GenerateItemCode generate, required BindIdentifier bindIdentifier, this.itemId})
      : _generate = generate,
        _bindIdentifier = bindIdentifier,
        super(const GenerateCodeState());

  final GenerateItemCode _generate;
  final BindIdentifier _bindIdentifier;
  final String? itemId;

  /// Saca un número nuevo.
  Future<void> draw() async {
    try {
      final Ean13 number = await _generate();
      if (!isClosed) {
        emit(state.copyWith(number: number, error: () => null));
      }
    } catch (error) {
      _fail(error);
    }
  }

  void setFormat(CodeFormat format) => emit(state.copyWith(format: format));

  /// Asocia los identificadores al objeto, todos o ninguno.
  Future<void> save() async {
    final String? itemId = this.itemId;
    if (itemId == null || state.number == null || state.status != GenerateCodeStatus.editing) {
      return;
    }
    emit(state.copyWith(status: GenerateCodeStatus.saving, error: () => null));
    try {
      await _bindIdentifier.all(itemId, state.identifiers);
      if (!isClosed) {
        emit(state.copyWith(status: GenerateCodeStatus.saved));
      }
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    if (!isClosed) {
      emit(state.copyWith(status: GenerateCodeStatus.editing, error: () => error));
    }
  }
}
