import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import '../../domain/use_cases/change_quantity.dart';
import '../../domain/use_cases/delete_item.dart';
import '../../domain/use_cases/item_queries.dart';
import '../../domain/use_cases/move_item.dart';
import '../../domain/use_cases/unbind_identifier.dart';

enum ItemDetailStatus { loading, loaded, missing }

class ItemDetailState extends Equatable {
  const ItemDetailState({
    this.status = ItemDetailStatus.loading,
    this.item,
    this.identifiers = const <PhysicalIdentifier>[],
    this.events = const <ItemEvent>[],
    this.path = const <HouseholdItem>[],
    this.isContainer = false,
    this.children = const <HouseholdItem>[],
    this.containerIds = const <String>{},
    this.descendantCount = 0,
    this.depth = 1,
    this.maxDepth = ContainmentPolicy.defaultMaxDepth,
    this.quantityError,
  });

  final ItemDetailStatus status;
  /// Con la cantidad que se está ajustando, aunque aún no se haya guardado.
  final HouseholdItem? item;
  final List<PhysicalIdentifier> identifiers;
  final List<ItemEvent> events;

  /// Contenedores del objeto, del más externo al más interno.
  final List<HouseholdItem> path;

  /// Si puede contener objetos (`ItemTree.isContainer`).
  final bool isContainer;

  /// Contenido directo, ordenado por nombre.
  final List<HouseholdItem> children;

  /// Los de [children] que a su vez son contenedores.
  final Set<String> containerIds;

  /// Cuántos objetos contiene a cualquier profundidad.
  final int descendantCount;

  /// Nivel del objeto (1 si no está dentro de nada) y máximo permitido.
  final int depth;
  final int maxDepth;

  /// Por qué no se guardó el último ajuste de la cantidad, o `null`.
  final Object? quantityError;

  /// Se puede crear o meter un objeto suelto dentro de este.
  bool get canHoldMore => depth < maxDepth;

  /// Contiene objetos por debajo del nivel máximo (se bajó el límite).
  bool get isOverflowing => depth >= maxDepth && children.isNotEmpty;

  @override
  List<Object?> get props => <Object?>[
        status,
        item,
        identifiers,
        events,
        path,
        isContainer,
        children,
        containerIds,
        descendantCount,
        depth,
        maxDepth,
        quantityError,
      ];
}

/// Detalle reactivo de un objeto: datos, ubicación, contenido,
/// identificadores e historial (Cubit, §11.1). Las escrituras (quitar un
/// identificador, sacarlo del contenedor) se reflejan a través de los mismos
/// streams.
class ItemDetailCubit extends Cubit<ItemDetailState> {
  ItemDetailCubit(
    this.itemId, {
    required WatchItem watchItem,
    required WatchItemIdentifiers watchItemIdentifiers,
    required WatchItemEvents watchItemEvents,
    required WatchItemTree watchItemTree,
    required UnbindIdentifier unbindIdentifier,
    required MoveItem moveItem,
    required DeleteItem deleteItem,
    required ChangeQuantity changeQuantity,
    required ContainmentPolicy containmentPolicy,
  })  : _unbindIdentifier = unbindIdentifier,
        _moveItem = moveItem,
        _deleteItem = deleteItem,
        _changeQuantity = changeQuantity,
        _policy = containmentPolicy,
        super(ItemDetailState(maxDepth: containmentPolicy.maxDepth)) {
    _subscriptions = <StreamSubscription<Object?>>[
      watchItem(itemId).listen((HouseholdItem? item) {
        _itemLoaded = true;
        _item = item;
        _emitCombined();
      }),
      watchItemIdentifiers(itemId).listen((List<PhysicalIdentifier> identifiers) {
        _identifiers = identifiers;
        _emitCombined();
      }),
      watchItemEvents(itemId).listen((List<ItemEvent> events) {
        _events = events;
        _emitCombined();
      }),
      watchItemTree().listen((ItemTree tree) {
        _tree = tree;
        _emitCombined();
      }),
    ];
  }

  final String itemId;
  final UnbindIdentifier _unbindIdentifier;
  final MoveItem _moveItem;
  final DeleteItem _deleteItem;
  final ChangeQuantity _changeQuantity;
  final ContainmentPolicy _policy;
  late final List<StreamSubscription<Object?>> _subscriptions;
  bool _itemLoaded = false;
  HouseholdItem? _item;
  List<PhysicalIdentifier> _identifiers = const <PhysicalIdentifier>[];
  List<ItemEvent> _events = const <ItemEvent>[];
  ItemTree? _tree;

  /// Cuánto se espera sin toques antes de guardar la cantidad: varios seguidos
  /// son una sola escritura y una sola línea del historial.
  static const Duration quantityDelay = Duration(milliseconds: 800);

  /// Cantidad ajustada que aún no se ha guardado.
  int? _pendingQuantity;
  Timer? _quantityTimer;
  Future<void> _quantitySaving = Future<void>.value();
  Object? _quantityError;

  void _emitCombined() {
    final ItemTree? tree = _tree;
    final int? pendingQuantity = _pendingQuantity;
    final List<HouseholdItem> children = tree?.childrenOf(itemId) ?? const <HouseholdItem>[];
    emit(
      ItemDetailState(
        status: !_itemLoaded
            ? ItemDetailStatus.loading
            : (_item == null ? ItemDetailStatus.missing : ItemDetailStatus.loaded),
        item: pendingQuantity == null ? _item : _item?.copyWith(quantity: () => pendingQuantity),
        identifiers: _identifiers,
        events: _events,
        path: tree?.pathOf(itemId) ?? const <HouseholdItem>[],
        isContainer: tree?.isContainer(itemId) ?? false,
        children: children,
        containerIds: <String>{
          for (final HouseholdItem child in children)
            if (tree!.isContainer(child.id)) child.id,
        },
        descendantCount: tree?.descendantsOf(itemId).length ?? 0,
        depth: tree?.depthOf(itemId) ?? 1,
        maxDepth: _policy.maxDepth,
        quantityError: _quantityError,
      ),
    );
  }

  /// Ajusta la cantidad: se ve al momento y se guarda [quantityDelay] después
  /// del último toque, o antes con [saveQuantity].
  void setQuantity(int quantity) {
    if (quantity < 0 || quantity > ItemValidator.maxQuantity) {
      return;
    }
    _pendingQuantity = quantity;
    _quantityError = null;
    _quantityTimer?.cancel();
    _quantityTimer = Timer(quantityDelay, saveQuantity);
    _emitCombined();
  }

  /// Guarda ya la cantidad ajustada, si la hay. Hace falta antes de abrir algo
  /// que lea el objeto guardado. Si falla, vuelve la anterior y el motivo queda
  /// en `quantityError`.
  Future<void> saveQuantity() {
    _quantityTimer?.cancel();
    return _quantitySaving = _quantitySaving.then((_) => _writeQuantity());
  }

  Future<void> _writeQuantity() async {
    final int? quantity = _pendingQuantity;
    if (quantity == null) {
      return;
    }
    try {
      final HouseholdItem saved = await _changeQuantity(itemId, quantity);
      // Sin esperar al stream, para no enseñar un momento la anterior.
      if (_item?.updatedAt.isBefore(saved.updatedAt) ?? false) {
        _item = saved;
      }
    } catch (error) {
      _quantityError = error;
    }
    // Si se siguió ajustando mientras se guardaba, queda pendiente lo nuevo.
    if (_pendingQuantity == quantity) {
      _pendingQuantity = null;
    }
    if (!isClosed) {
      _emitCombined();
    }
  }

  /// Quita el identificador del objeto. Devuelve el error, o `null` si se
  /// quitó.
  Future<Object?> removeIdentifier(PhysicalIdentifier identifier) async {
    try {
      await _unbindIdentifier(itemId, identifierId: identifier.id);
      return null;
    } catch (error) {
      return error;
    }
  }

  /// Saca el objeto de su contenedor. Devuelve el error, o `null` si salió.
  Future<Object?> moveOut() async {
    await saveQuantity();
    try {
      await _moveItem(itemId, parentId: null);
      return null;
    } catch (error) {
      return error;
    }
  }

  /// Borra el objeto y decide qué pasa con lo que contiene. Devuelve el
  /// error, o `null` si se borró.
  Future<Object?> delete(DeletedContents contents) async {
    await saveQuantity();
    try {
      await _deleteItem(itemId, contents: contents);
      return null;
    } catch (error) {
      return error;
    }
  }

  @override
  Future<void> close() async {
    await saveQuantity();
    for (final StreamSubscription<Object?> subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}
