import 'dart:math';

import 'package:core_contracts/core_contracts.dart';
import 'package:core_di/core_di.dart';
import 'package:core_events/core_events.dart';
import 'package:core_hardware/core_hardware.dart';
import 'package:core_share/core_share.dart';
import 'package:core_ui/core_ui.dart';
import 'package:core_utils/core_utils.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:item_tracker_domain/item_tracker_domain.dart';

import 'src/domain/use_cases/add_item_event.dart';
import 'src/domain/use_cases/bind_identifier.dart';
import 'src/domain/use_cases/change_quantity.dart';
import 'src/domain/use_cases/create_item.dart';
import 'src/domain/use_cases/delete_item.dart';
import 'src/domain/use_cases/find_item_by_identifier.dart';
import 'src/domain/use_cases/generate_item_code.dart';
import 'src/domain/use_cases/item_queries.dart';
import 'src/domain/use_cases/move_item.dart';
import 'src/domain/use_cases/unbind_identifier.dart';
import 'src/domain/use_cases/update_item.dart';
import 'src/i18n/strings.g.dart' as i18n;
import 'src/item_tracker_dependencies.dart';
import 'src/presentation/add_event/add_event_cubit.dart';
import 'src/presentation/add_event/add_event_screen.dart';
import 'src/presentation/associate/associate_cubit.dart';
import 'src/presentation/associate/associate_screen.dart';
import 'src/presentation/code/code_screen.dart';
import 'src/presentation/code/generate_code_cubit.dart';
import 'src/presentation/code/generate_code_screen.dart';
import 'src/presentation/code/item_code.dart';
import 'src/presentation/code/item_code_view.dart';
import 'src/presentation/dashboard/item_tracker_dashboard_tile.dart';
import 'src/presentation/detail/item_detail_cubit.dart';
import 'src/presentation/detail/item_detail_screen.dart';
import 'src/presentation/form/item_form_cubit.dart';
import 'src/presentation/form/item_form_screen.dart';
import 'src/presentation/item_tracker_routes.dart';
import 'src/presentation/list/item_list_cubit.dart';
import 'src/presentation/list/item_list_screen.dart';
import 'src/presentation/move/move_item_cubit.dart';
import 'src/presentation/move/move_item_screen.dart';
import 'src/presentation/not_found/not_found_screen.dart';
import 'src/presentation/scan/scan_bloc.dart';
import 'src/presentation/scan/scan_screen.dart';

/// Plugin de identificación y seguimiento de objetos (§8).
///
/// Dependencias que toma del `ServiceLocator` de la app (scope base):
/// - `HouseholdItemRepository` (obligatorio), que registra el adaptador de
///   almacenamiento que elige la app (p. ej. `ItemTrackerIsar`). En tests,
///   `InMemoryHouseholdItemRepository` de `package:plugin_item_tracker/testing.dart`.
/// - `CameraIdentifierScanner` y `NfcIdentifierScanner` (factorías: un
///   escáner nuevo en cada `get`) y `HardwarePermissions` (obligatorios),
///   que registran los adaptadores de hardware que elige la app (p. ej.
///   `MobileScannerHardware`, `NfcManagerHardware` y
///   `PermissionHandlerHardware`). Los parámetros del constructor los
///   sustituyen, p. ej. por los fakes de `package:core_hardware/testing.dart`.
/// - `ShareService` (opcional): sin él no se ofrece compartir la imagen de un
///   código.
/// - `EventBus`, `IdGenerator` y `Clock` (opcionales: si faltan usa los
///   suyos).
///
/// El nivel máximo de anidamiento de objetos se configura al compilar con
/// `--dart-define=ITEM_TRACKER_MAX_DEPTH=<n>` (por defecto
/// [ContainmentPolicy.defaultMaxDepth]); [maxContainmentDepth] lo sustituye.
class ItemTrackerPlugin implements HomePlugin {
  ItemTrackerPlugin({
    required ServiceLocator locator,
    CameraScannerFactory? cameraScannerFactory,
    NfcScannerFactory? nfcScannerFactory,
    HardwarePermissions? permissions,
    LocalizationCoordinator? localization,
    int? maxContainmentDepth,
    Random? random,
  }) : _locator = locator,
       _containmentPolicy = ContainmentPolicy.fromConfiguredDepth(
         maxContainmentDepth ?? configuredMaxDepth,
       ),
       _cameraScannerFactory = cameraScannerFactory,
       _nfcScannerFactory = nfcScannerFactory,
       _permissions = permissions,
       _random = random ?? Random.secure(),
       _localization = localization ?? LocalizationCoordinator.instance;

  static const String pluginId = 'item_tracker';

  /// Valor de `--dart-define=ITEM_TRACKER_MAX_DEPTH`.
  static const int configuredMaxDepth = int.fromEnvironment(
    'ITEM_TRACKER_MAX_DEPTH',
    defaultValue: ContainmentPolicy.defaultMaxDepth,
  );

  final ServiceLocator _locator;
  final CameraScannerFactory? _cameraScannerFactory;
  final NfcScannerFactory? _nfcScannerFactory;
  final HardwarePermissions? _permissions;
  final LocalizationCoordinator _localization;
  final ContainmentPolicy _containmentPolicy;

  /// Para los números de los códigos que se generan.
  final Random _random;

  ItemTrackerDependencies get _dependencies =>
      _locator.get<ItemTrackerDependencies>();

  @override
  String get id => pluginId;

  @override
  String get nameKey => 'itemTracker.title';

  @override
  String get descriptionKey => 'itemTracker.description';

  @override
  IconData get icon => AppIcons.scanLine;

  @override
  String get version => '5.0.0';

  /// Siempre disponible: sin cámara ni NFC queda la entrada manual. Cada modo
  /// de escaneo comprueba su propio hardware.
  @override
  Future<bool> isAvailable() async => true;

  /// Registra el idioma y las traducciones del plugin. La app lo llama al
  /// registrar el plugin, aunque esté desactivado, para que el catálogo pueda
  /// mostrar su nombre ([nameKey]). Es idempotente.
  ///
  /// La app reemplaza textos del plugin con
  /// `LocalizationCoordinator.overrideTranslations(pluginId, …)`.
  void registerLocalization() {
    _localization.register(
      pluginId,
      (String code) => i18n.LocaleSettings.setLocaleRawSync(code),
      translate: (String key) {
        final Object? value = i18n.itemTrackerStrings[key];
        return value is String ? value : null;
      },
      override: (String code, Map<String, Object?> overrides) =>
          i18n.LocaleSettings.instance.overrideTranslationsFromMapSync(
            locale: i18n.AppLocaleUtils.parse(code),
            isFlatMap: false,
            map: overrides,
          ),
    );
  }

  @override
  Future<void> initialize() async {
    registerLocalization();
    await _locator.pushScope(
      pluginId,
      init: (ServiceLocator locator) {
        final HouseholdItemRepository repository = locator
            .get<HouseholdItemRepository>();
        final CameraScannerFactory cameraScannerFactory =
            _cameraScannerFactory ??
            _registeredFactory<CameraIdentifierScanner>(locator);
        final NfcScannerFactory nfcScannerFactory =
            _nfcScannerFactory ??
            _registeredFactory<NfcIdentifierScanner>(locator);
        final HardwarePermissions permissions =
            _permissions ?? locator.get<HardwarePermissions>();
        final IdGenerator ids = locator.isRegistered<IdGenerator>()
            ? locator.get<IdGenerator>()
            : const UuidV4Generator();
        final Clock clock = locator.isRegistered<Clock>()
            ? locator.get<Clock>()
            : const SystemClock();
        final EventBus eventBus;
        if (locator.isRegistered<EventBus>()) {
          eventBus = locator.get<EventBus>();
        } else {
          eventBus = EventBus();
          locator.registerSingleton(
            eventBus,
            dispose: (EventBus bus) => bus.dispose(),
          );
        }
        locator.registerSingleton(
          ItemTrackerDependencies(
            createItem: CreateItem(
              repository,
              ids,
              clock,
              eventBus,
              _containmentPolicy,
            ),
            updateItem: UpdateItem(repository, ids, clock),
            changeQuantity: ChangeQuantity(repository, ids, clock),
            moveItem: MoveItem(repository, ids, clock, _containmentPolicy),
            deleteItem: DeleteItem(repository, ids, clock),
            bindIdentifier: BindIdentifier(repository, ids, clock),
            unbindIdentifier: UnbindIdentifier(repository, ids, clock),
            generateItemCode: GenerateItemCode(repository, _random),
            addItemEvent: AddItemEvent(repository, ids, clock),
            findItemByIdentifier: FindItemByIdentifier(repository),
            getItem: GetItem(repository),
            watchItem: WatchItem(repository),
            watchItems: WatchItems(repository),
            watchItemTree: WatchItemTree(repository),
            searchItems: SearchItems(repository),
            watchItemIdentifiers: WatchItemIdentifiers(repository),
            watchItemEvents: WatchItemEvents(repository),
            cameraScannerFactory: cameraScannerFactory,
            nfcScannerFactory: nfcScannerFactory,
            permissions: permissions,
            containmentPolicy: _containmentPolicy,
            ids: ids,
            clock: clock,
            shareService: () => _locator.isRegistered<ShareService>()
                ? _locator.get<ShareService>()
                : null,
          ),
        );
      },
    );
  }

  /// Factoría que pide al locator un escáner nuevo cada vez. Falla al
  /// inicializar, no al escanear, si ningún adaptador lo registró.
  static T Function() _registeredFactory<T extends Object>(
    ServiceLocator locator,
  ) {
    if (!locator.isRegistered<T>()) {
      throw StateError(
        'Falta $T en el ServiceLocator: la app debe elegir su adaptador de hardware.',
      );
    }
    return () => locator.get<T>();
  }

  @override
  Future<void> dispose() => _locator.dropScope(pluginId);

  @override
  Widget buildDashboardTile(BuildContext context) =>
      ItemTrackerDashboardTile(watchItems: _dependencies.watchItems);

  @override
  List<RouteBase> get routes => <RouteBase>[
    GoRoute(
      path: ItemTrackerRoutes.base,
      redirect: (_, _) => ItemTrackerRoutes.scan,
    ),
    GoRoute(
      path: ItemTrackerRoutes.scan,
      builder: (BuildContext context, GoRouterState state) {
        final ItemTrackerDependencies deps = _dependencies;
        return BlocProvider<ScanBloc>(
          create: (_) => ScanBloc(
            findItemByIdentifier: deps.findItemByIdentifier,
            cameraScannerFactory: deps.cameraScannerFactory,
            nfcScannerFactory: deps.nfcScannerFactory,
            permissions: deps.permissions,
          )..add(const ScanStarted()),
          child: const ScanScreen(),
        );
      },
    ),
    GoRoute(
      path: ItemTrackerRoutes.items,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<ItemListCubit>(
            create: (_) => ItemListCubit(_dependencies.watchItemTree),
            child: const ItemListScreen(),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.notFound,
      redirect: (_, GoRouterState state) =>
          ItemTrackerRoutes.identifierFrom(state.uri.queryParameters) == null
          ? ItemTrackerRoutes.scan
          : null,
      builder: (BuildContext context, GoRouterState state) => NotFoundScreen(
        identifier: ItemTrackerRoutes.identifierFrom(
          state.uri.queryParameters,
        )!,
      ),
    ),
    // `create` y `associate` van antes de `item/:id` para que no se tomen como un ID.
    GoRoute(
      path: ItemTrackerRoutes.create,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<ItemFormCubit>(
            create: (_) => ItemFormCubit.create(
              createItem: _dependencies.createItem,
              ids: _dependencies.ids,
              identifier: ItemTrackerRoutes.identifierFrom(
                state.uri.queryParameters,
              ),
              parentId: state.uri.queryParameters['parent'],
              isContainer: state.uri.queryParameters['container'] == 'true',
              watchItemTree: _dependencies.watchItemTree,
            ),
            child: ItemFormScreen(today: _dependencies.clock.today),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.associate,
      redirect: (_, GoRouterState state) =>
          ItemTrackerRoutes.identifierFrom(state.uri.queryParameters) == null
          ? ItemTrackerRoutes.scan
          : null,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<AssociateCubit>(
            create: (_) => AssociateCubit(
              identifier: ItemTrackerRoutes.identifierFrom(
                state.uri.queryParameters,
              )!,
              searchItems: _dependencies.searchItems,
              bindIdentifier: _dependencies.bindIdentifier,
            ),
            child: const AssociateScreen(),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.detailPattern,
      builder: (BuildContext context, GoRouterState state) {
        final ItemTrackerDependencies deps = _dependencies;
        return BlocProvider<ItemDetailCubit>(
          create: (_) => ItemDetailCubit(
            state.pathParameters['id']!,
            watchItem: deps.watchItem,
            watchItemIdentifiers: deps.watchItemIdentifiers,
            watchItemEvents: deps.watchItemEvents,
            watchItemTree: deps.watchItemTree,
            unbindIdentifier: deps.unbindIdentifier,
            moveItem: deps.moveItem,
            deleteItem: deps.deleteItem,
            changeQuantity: deps.changeQuantity,
            containmentPolicy: deps.containmentPolicy,
          ),
          child: const ItemDetailScreen(),
        );
      },
    ),
    GoRoute(
      path: ItemTrackerRoutes.editPattern,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<ItemFormCubit>(
            create: (_) => ItemFormCubit.edit(
              state.pathParameters['id']!,
              getItem: _dependencies.getItem,
              updateItem: _dependencies.updateItem,
              ids: _dependencies.ids,
              watchItemTree: _dependencies.watchItemTree,
            ),
            child: ItemFormScreen(today: _dependencies.clock.today),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.addEventPattern,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<AddEventCubit>(
            create: (_) => AddEventCubit(
              state.pathParameters['id']!,
              addItemEvent: _dependencies.addItemEvent,
            ),
            child: const AddEventScreen(),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.movePattern,
      builder: (BuildContext context, GoRouterState state) =>
          BlocProvider<MoveItemCubit>(
            create: (_) => MoveItemCubit(
              state.pathParameters['id']!,
              watchItemTree: _dependencies.watchItemTree,
              moveItem: _dependencies.moveItem,
              containmentPolicy: _dependencies.containmentPolicy,
            ),
            child: const MoveItemScreen(),
          ),
    ),
    GoRoute(
      path: ItemTrackerRoutes.addIdentifierPattern,
      builder: (BuildContext context, GoRouterState state) {
        final ItemTrackerDependencies deps = _dependencies;
        return BlocProvider<ScanBloc>(
          create: (_) => ScanBloc(
            findItemByIdentifier: deps.findItemByIdentifier,
            cameraScannerFactory: deps.cameraScannerFactory,
            nfcScannerFactory: deps.nfcScannerFactory,
            permissions: deps.permissions,
            bindToItemId: state.pathParameters['id']!,
            bindIdentifier: deps.bindIdentifier,
          )..add(const ScanStarted()),
          child: const ScanScreen(),
        );
      },
    ),
    GoRoute(
      path: ItemTrackerRoutes.pickScanned,
      builder: (BuildContext context, GoRouterState state) {
        final ItemTrackerDependencies deps = _dependencies;
        return BlocProvider<ScanBloc>(
          create: (_) => ScanBloc(
            findItemByIdentifier: deps.findItemByIdentifier,
            cameraScannerFactory: deps.cameraScannerFactory,
            nfcScannerFactory: deps.nfcScannerFactory,
            permissions: deps.permissions,
            picking: true,
          )..add(const ScanStarted()),
          child: const ScanScreen(),
        );
      },
    ),
    for (final String path in <String>[
      ItemTrackerRoutes.pickGeneratedPattern,
      ItemTrackerRoutes.generateCodePattern,
    ])
      GoRoute(
        path: path,
        builder: (BuildContext context, GoRouterState state) =>
            BlocProvider<GenerateCodeCubit>(
              create: (_) => GenerateCodeCubit(
                generate: _dependencies.generateItemCode,
                bindIdentifier: _dependencies.bindIdentifier,
                itemId: state.pathParameters['id'],
              )..draw(),
              child: GenerateCodeScreen(
                itemName: ItemTrackerRoutes.nameFrom(state.uri.queryParameters),
                shareService: _dependencies.shareService,
              ),
            ),
      ),
    GoRoute(
      path: ItemTrackerRoutes.codePattern,
      redirect: (_, GoRouterState state) => _codeFrom(state) == null
          ? ItemTrackerRoutes.detail(state.pathParameters['id']!)
          : null,
      builder: (BuildContext context, GoRouterState state) {
        final ItemCode code = _codeFrom(state)!;
        return CodeScreen(
          title: codeTypeName(code.type),
          subtitle: ItemTrackerRoutes.nameFrom(state.uri.queryParameters),
          codes: <ItemCode>[code],
          shareService: _dependencies.shareService,
        );
      },
    ),
  ];

  /// El código de la ruta, o `null` si falta o no se puede dibujar.
  static ItemCode? _codeFrom(GoRouterState state) =>
      switch (ItemTrackerRoutes.identifierFrom(state.uri.queryParameters)) {
        (:final String rawValue, :final IdentifierType type) => ItemCode.of(
          rawValue: rawValue,
          type: type,
        ),
        null => null,
      };
}
