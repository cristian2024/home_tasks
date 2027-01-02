import 'package:core_share/core_share.dart';
import 'package:core_share/testing.dart';
import 'package:core_sync/core_sync.dart';
import 'package:core_sync/testing.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home_utility_app/sync/away/away_guide.dart';
import 'package:home_utility_app/sync/away/away_section.dart';
import 'package:home_utility_app/sync/away/away_server_cubit.dart';
import 'package:sync_engine/sync_engine.dart';

import 'helpers/synced_device.dart';

const String _url = 'https://casa.supabase.co';
const String _key = 'sb_publishable_prueba';
const String _address = '$_url#$_key';
const double _largeText = 2;

/// Anuncios hechos a los lectores de pantalla durante el test.
List<String> _recordAnnouncements(WidgetTester tester) {
  final List<String> announcements = <String>[];
  tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (Object? message) async {
      if (message case {
        'type': 'announce',
        'data': final Map<Object?, Object?> data,
      }) {
        announcements.add(data['message']! as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger
        .setMockDecodedMessageHandler<Object?>(
          SystemChannels.accessibility,
          null,
        ),
  );
  return announcements;
}

void _mockClipboard(WidgetTester tester, String? text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async =>
        call.method == 'Clipboard.getData' && text != null
        ? <String, Object?>{'text': text}
        : null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

void main() {
  late InMemoryMailboxServer server;
  final List<SyncedDevice> devices = <SyncedDevice>[];

  setUp(() => server = InMemoryMailboxServer());

  /// Libera los dispositivos dentro del test, como en `sync_test.dart`.
  void awayTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgets(description, (WidgetTester tester) async {
    try {
      await body(tester);
    } finally {
      await tester.pumpWidget(const SizedBox());
      for (final SyncedDevice device in devices) {
        await device.dispose();
      }
      devices.clear();
    }
  });

  Future<SyncedDevice> device(String name) async {
    final SyncedDevice created = await SyncedDevice.create(
      name,
      network: InMemorySyncNetwork(),
      servers: <String, InMemoryMailboxServer>{_address: server},
    );
    devices.add(created);
    return created;
  }

  /// Un dispositivo que creó su hogar, con [address] como servidor.
  Future<SyncedDevice> creator({String? address}) async {
    final SyncedDevice created = await device('Teléfono A');
    await created.sync.households.create();
    if (address != null) {
      await created.sync.mailbox.setAddress(address);
    }
    return created;
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openServer(WidgetTester tester, String row) async {
    await scrollTo(tester, find.text(row));
    await tester.tap(find.text(row));
    await tester.pumpAndSettle();
  }

  Future<void> fill(
    WidgetTester tester, {
    String url = _url,
    String key = _key,
  }) async {
    await tester.enterText(find.byType(TextField).first, url);
    await tester.enterText(find.byType(TextField).last, key);
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.text('Comprobar y guardar'));
    await tester.pumpAndSettle();
  }

  Future<SyncedDevice> openForm(WidgetTester tester) async {
    final SyncedDevice phone = await creator();
    await phone.harness.pump(tester, initialLocation: '/settings/sync');
    await openServer(tester, 'Sincronizar fuera de casa');
    return phone;
  }

  group('configurar', () {
    awayTest('comprueba el servidor, lo guarda y lo cuenta al volver', (
      WidgetTester tester,
    ) async {
      final List<String> announcements = _recordAnnouncements(tester);
      final SyncedDevice phone = await openForm(tester);
      await fill(tester);
      await submit(tester);

      expect(await phone.sync.mailbox.address(), _address);
      expect(announcements, contains('Comprobando…'));
      expect(find.text('Servidor guardado'), findsOneWidget);
      expect(find.text('Servidor del hogar'), findsOneWidget);
      expect(find.textContaining('Funcionando · '), findsOneWidget);
      expect(
        find.textContaining('Los demás teléfonos lo recibirán'),
        findsOneWidget,
      );
    });

    awayTest('los errores de cada dato salen juntos, sin llamar al servidor', (
      WidgetTester tester,
    ) async {
      await openForm(tester);
      await submit(tester);
      expect(find.text('Pega la dirección del proyecto.'), findsOneWidget);
      expect(find.text('Pega la clave pública del proyecto.'), findsOneWidget);

      await fill(
        tester,
        url: 'https://supabase.com/dashboard/project/abc',
        key: 'sb_secret_prueba',
      );
      await submit(tester);
      expect(
        find.textContaining('Esta no es la dirección de un proyecto.'),
        findsOneWidget,
      );
      expect(find.textContaining('Esta es la clave secreta'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byType(TextField).first)
            .focusNode!
            .hasFocus,
        isTrue,
        reason: 'el foco va al primer dato con error',
      );

      await fill(tester, key: 'https://otra-cosa');
      await submit(tester);
      expect(
        find.textContaining('Esta no es la clave pública.'),
        findsOneWidget,
      );
      expect(server.requests, 0);
    });

    awayTest('«Pegar» quita los espacios y anuncia el campo, no el valor', (
      WidgetTester tester,
    ) async {
      final List<String> announcements = _recordAnnouncements(tester);
      await openForm(tester);

      _mockClipboard(tester, ' $_key\n');
      await scrollTo(tester, find.text('Pegar').last);
      await tester.tap(find.text('Pegar').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).last).controller!.text,
        _key,
      );
      expect(announcements, <String>['Clave pública: pegado']);

      _mockClipboard(tester, null);
      await tester.tap(find.text('Pegar').last);
      await tester.pumpAndSettle();
      expect(find.text('No hay ningún texto copiado.'), findsOneWidget);
    });

    awayTest('una clave rechazada se explica en su campo hasta que se cambia', (
      WidgetTester tester,
    ) async {
      final SyncedDevice phone = await openForm(tester);
      server.failure = MailboxFailure.denied;
      await fill(tester);
      await submit(tester);

      final Finder error = find.textContaining('no acepta esta clave');
      expect(error, findsOneWidget);
      expect(await phone.sync.mailbox.address(), isNull);

      await tester.enterText(find.byType(TextField).last, '${_key}2');
      await tester.pumpAndSettle();
      expect(error, findsNothing);
    });

    for (final (MailboxFailure failure, String text)
        in <(MailboxFailure, String)>[
          (MailboxFailure.notFound, 'falta preparar el servidor'),
          (MailboxFailure.paused, 'Supabase pausó este servidor'),
          (MailboxFailure.full, 'Este servidor no tiene espacio'),
          (MailboxFailure.closed, 'No se pudo completar la acción'),
        ]) {
      awayTest('con el fallo ${failure.name}, avisa y no guarda', (
        WidgetTester tester,
      ) async {
        final List<String> announcements = _recordAnnouncements(tester);
        final SyncedDevice phone = await openForm(tester);
        server.failure = failure;
        await fill(tester);
        await submit(tester);

        expect(find.textContaining(text), findsOneWidget);
        expect(announcements.last, contains(text));
        expect(find.text('Guardar sin comprobar'), findsNothing);
        expect(await phone.sync.mailbox.address(), isNull);
      });
    }

    awayTest('sin respuesta, se puede reintentar o guardar sin comprobar', (
      WidgetTester tester,
    ) async {
      final SyncedDevice phone = await openForm(tester);
      server.failure = MailboxFailure.unreachable;
      await fill(tester);
      await submit(tester);
      expect(find.textContaining('No se pudo comprobar.'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(await phone.sync.mailbox.address(), isNull);

      await tester.tap(find.text('Guardar sin comprobar'));
      await tester.pumpAndSettle();
      expect(await phone.sync.mailbox.address(), _address);
      expect(find.text('Servidor guardado sin comprobar'), findsOneWidget);
      expect(
        find.textContaining('Sin conexión con el servidor.'),
        findsOneWidget,
      );
    });

    awayTest('mientras comprueba, los dos datos quedan de solo lectura', (
      WidgetTester tester,
    ) async {
      final SyncedDevice phone = await openForm(tester);
      await fill(tester);
      await tester.tap(find.text('Comprobar y guardar'));
      await tester.pump(Duration.zero);

      expect(find.text('Comprobando…'), findsOneWidget);
      for (final TextField field in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(field.readOnly, isTrue);
      }
      await tester.pumpAndSettle();
      expect(await phone.sync.mailbox.address(), _address);
    });

    awayTest('la guía se envía con el adaptador de compartir', (
      WidgetTester tester,
    ) async {
      final FakeShareService share = FakeShareService();
      final SyncedDevice phone = await creator();
      phone.harness.locator.registerSingleton<ShareService>(share);
      await phone.harness.pump(
        tester,
        initialLocation: '/settings/sync/server',
      );

      await tester.tap(find.text('Enviarme la guía'));
      await tester.pumpAndSettle();

      expect(share.sharedTexts, <String>[AwayGuide.urlFor('es')]);
      expect(AwayGuide.urlFor('en'), endsWith('/en.md'));
      expect(AwayGuide.urlFor('fr'), AwayGuide.urlFor('es'));
    });
  });

  test('si se sale mientras comprueba, no guarda el servidor', () async {
    final SyncedDevice phone = await creator();
    final AwayServerCubit cubit = AwayServerCubit(
      mailbox: phone.sync.mailbox,
      mailboxSync: phone.sync.mailboxSync,
    );
    await cubit.load();

    final Future<void> checking = cubit.checkAndSave(url: _url, key: _key);
    expect(cubit.state.phase, AwayServerPhase.checking);
    await cubit.close();
    await checking;

    expect(server.requests, greaterThan(0));
    expect(await phone.sync.mailbox.address(), isNull);
    await phone.dispose();
    devices.clear();
  });

  group('con servidor', () {
    awayTest('se pueden ver sus datos y dejar de usarlo', (
      WidgetTester tester,
    ) async {
      final SyncedDevice phone = await creator(address: _address);
      await phone.harness.pump(tester, initialLocation: '/settings/sync');
      await openServer(tester, 'Servidor del hogar');

      expect(find.text(_url), findsOneWidget);
      expect(find.text(_key), findsOneWidget);
      expect(find.text('Primero, en un ordenador'), findsNothing);

      await tester.tap(find.text('Dejar de sincronizar fuera de casa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(await phone.sync.mailbox.address(), _address);

      await tester.tap(find.text('Dejar de sincronizar fuera de casa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dejar de usarlo'));
      await tester.pumpAndSettle();

      expect(await phone.sync.mailbox.address(), isNull);
      expect(find.text('Ya no se sincroniza fuera de casa'), findsOneWidget);
      expect(find.text('Sincronizar fuera de casa'), findsOneWidget);
    });

    awayTest('el código del hogar avisa de que sirve también fuera de casa', (
      WidgetTester tester,
    ) async {
      final SyncedDevice phone = await creator(address: _address);
      await phone.harness.pump(
        tester,
        initialLocation: '/settings/sync/invitation',
      );

      await tester.scrollUntilVisible(
        find.textContaining('también fuera de casa'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Quien escanee este código'), findsNothing);
    });

    awayTest('quien se une con el código recibe los datos sin coincidir en '
        'la WiFi', (WidgetTester tester) async {
      final SyncedDevice a = await creator(address: _address);
      await a.startHeadless();
      await a.sync.controller.syncNow();
      final SyncedDevice b = await device('Teléfono B');
      await b.sync.households.join(await a.sync.households.invitation());
      await b.harness.pump(tester, initialLocation: '/settings/sync');

      await scrollTo(tester, find.text('Servidor del hogar'));
      expect(find.textContaining('Funcionando · '), findsOneWidget);
      expect(
        tester
            .widget<AppSettingsTile>(
              find.ancestor(
                of: find.text('Servidor del hogar'),
                matching: find.byType(AppSettingsTile),
              ),
            )
            .onTap,
        isNull,
        reason: 'solo lo cambia quien creó el hogar',
      );
    });
  });

  group('AwaySection', () {
    final DateTime lastSyncAt = DateTime.utc(2027, 1, 2, 12);

    MailboxStatus status(MailboxProblem? problem, {DateTime? at}) =>
        MailboxStatus(address: _address, problem: problem, lastSyncAt: at);

    Future<List<String>> show(
      WidgetTester tester,
      MailboxStatus? status, {
      bool isCreator = true,
      bool syncRequested = false,
      double textScale = 1,
    }) async {
      final List<String> taps = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: Scaffold(
              body: SingleChildScrollView(
                child: AwaySection(
                  server: status,
                  isCreator: isCreator,
                  syncRequested: syncRequested,
                  onConfigure: () => taps.add('configurar'),
                  onScanCode: () => taps.add('escanear'),
                ),
              ),
            ),
          ),
        ),
      );
      return taps;
    }

    testWidgets(
      'sin servidor, quien no creó el hogar solo lee quién lo activa',
      (WidgetTester tester) async {
        final List<String> taps = await show(tester, null, isCreator: false);

        await tester.tap(find.text('De momento, solo en casa'));
        expect(taps, isEmpty);
      },
    );

    for (final (MailboxProblem problem, String creatorText, String otherText)
        in <(MailboxProblem, String, String)>[
          (
            MailboxProblem.paused,
            'Reactívalo en supabase.com',
            'Quien lo creó puede reactivarlo',
          ),
          (MailboxProblem.full, 'no tiene espacio', 'no tiene espacio'),
          (
            MailboxProblem.denied,
            'no acepta los datos guardados',
            'Pídele a quien creó el hogar',
          ),
          (
            MailboxProblem.unreadable,
            'Algunos cambios no se pudieron recibir',
            'Algunos cambios no se pudieron recibir',
          ),
          (MailboxProblem.closed, 'cambió de clave', 'cambió de clave'),
          (MailboxProblem.unknown, 'Algo falló', 'Algo falló'),
        ]) {
      testWidgets('el aviso de ${problem.name} depende de quién lo mira', (
        WidgetTester tester,
      ) async {
        await show(tester, status(problem));
        expect(find.textContaining(creatorText), findsOneWidget);
        await show(tester, status(problem), isCreator: false);
        expect(find.textContaining(otherText), findsOneWidget);
      });
    }

    testWidgets('cada aviso con solución lleva a ella', (
      WidgetTester tester,
    ) async {
      List<String> taps = await show(tester, status(MailboxProblem.denied));
      await tester.tap(find.text('Revisar los datos'));
      expect(taps, <String>['configurar']);

      await show(tester, status(MailboxProblem.denied), isCreator: false);
      expect(find.text('Revisar los datos'), findsNothing);

      taps = await show(
        tester,
        status(MailboxProblem.closed),
        isCreator: false,
      );
      await tester.tap(find.text('Escanear el código'));
      expect(taps, <String>['escanear']);
    });

    testWidgets('sin conexión lo dice en la fila, sin aviso', (
      WidgetTester tester,
    ) async {
      await show(tester, status(MailboxProblem.unreachable, at: lastSyncAt));

      expect(find.byType(AppNote), findsNothing);
      expect(find.byIcon(AppIcons.cloudOff), findsOneWidget);
      expect(find.textContaining('Última vez: '), findsOneWidget);
    });

    testWidgets('«Sincronizando…» solo la primera vez o si se pidió', (
      WidgetTester tester,
    ) async {
      final Finder syncing = find.text('Sincronizando…');
      await show(tester, MailboxStatus(address: _address, syncing: true));
      expect(syncing, findsOneWidget);

      final MailboxStatus again = MailboxStatus(
        address: _address,
        syncing: true,
        lastSyncAt: lastSyncAt,
      );
      await show(tester, again);
      expect(syncing, findsNothing);
      await show(tester, again, syncRequested: true);
      expect(syncing, findsOneWidget);
    });

    testWidgets('anuncia los problemas y su solución, no cada sincronización', (
      WidgetTester tester,
    ) async {
      final List<String> announcements = _recordAnnouncements(tester);
      await show(tester, status(null, at: lastSyncAt));
      await show(
        tester,
        status(null, at: lastSyncAt.add(const Duration(minutes: 1))),
      );
      expect(announcements, isEmpty);

      await show(tester, status(MailboxProblem.full, at: lastSyncAt));
      await show(tester, status(null, at: lastSyncAt));
      expect(announcements, <String>[
        'El servidor no tiene espacio. En casa todo sigue funcionando.',
        'El servidor vuelve a funcionar.',
      ]);
    });

    testWidgets('cabe con el texto al 200 %', (WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(320, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await show(
        tester,
        status(MailboxProblem.closed, at: lastSyncAt),
        textScale: _largeText,
      );

      expect(tester.takeException(), isNull);
    });
  });

  awayTest('el formulario cabe al 200 % y cumple las guías de accesibilidad', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle semantics = tester.ensureSemantics();
    tester.platformDispatcher.textScaleFactorTestValue = _largeText;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final SyncedDevice phone = await creator();
    await phone.harness.pump(tester, initialLocation: '/settings/sync/server');

    expect(tester.takeException(), isNull);
    await scrollTo(tester, find.text('Comprobar y guardar'));
    await submit(tester);
    expect(tester.takeException(), isNull);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    expect(
      find.bySemanticsLabel('Pegar en Dirección del proyecto'),
      findsOneWidget,
    );
    semantics.dispose();
  });
}
