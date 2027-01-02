import 'package:bloc/bloc.dart';
import 'package:core_share/core_share.dart';
import 'package:core_sync/core_sync.dart';
import 'package:equatable/equatable.dart';
import 'package:sync_engine/sync_engine.dart';
import 'package:sync_supabase/sync_supabase.dart';

/// Cómo terminó la pantalla del servidor, para contarlo en la anterior.
enum AwayServerResult { saved, savedUnchecked, removed }

enum AwayServerPhase {
  /// Leyendo el servidor guardado.
  loading,
  editing,

  /// Comprobando o guardando: nada se puede cambiar.
  checking,

  /// Terminó, con [AwayServerState.result].
  done,
}

/// Por qué no se guardó el servidor.
enum AwayServerFailure {
  /// El servidor no acepta la clave. Va junto a su campo.
  keyRejected,

  /// Falta pegar en él el archivo de la guía.
  notReady,

  /// No respondió: el único caso en que se puede guardar sin comprobar.
  unreachable,
  paused,
  full,
  generic,
}

class AwayServerState extends Equatable {
  const AwayServerState({
    this.phase = AwayServerPhase.loading,
    this.savedUrl = '',
    this.savedKey = '',
    this.failure,
    this.attempt = 0,
    this.result,
  });

  final AwayServerPhase phase;

  /// Los dos datos del servidor guardado, o vacíos si no hay.
  final String savedUrl;
  final String savedKey;

  /// Problema del último intento, hasta que se cambia algo.
  final AwayServerFailure? failure;

  /// Cuenta los intentos, para avisar también si falla dos veces igual.
  final int attempt;
  final AwayServerResult? result;

  /// Si el hogar ya usa un servidor.
  bool get isConfigured => savedUrl.isNotEmpty;

  AwayServerState copyWith({
    AwayServerPhase? phase,
    String? savedUrl,
    String? savedKey,
    AwayServerFailure? Function()? failure,
    int? attempt,
    AwayServerResult? result,
  }) => AwayServerState(
    phase: phase ?? this.phase,
    savedUrl: savedUrl ?? this.savedUrl,
    savedKey: savedKey ?? this.savedKey,
    failure: failure == null ? this.failure : failure(),
    attempt: attempt ?? this.attempt,
    result: result ?? this.result,
  );

  @override
  List<Object?> get props => <Object?>[
    phase,
    savedUrl,
    savedKey,
    failure,
    attempt,
    result,
  ];
}

/// Elige el servidor con el que el hogar sincroniza fuera de casa: lo
/// comprueba antes de guardarlo. Si se cierra mientras tanto, no guarda nada.
class AwayServerCubit extends Cubit<AwayServerState> {
  AwayServerCubit({
    required HouseholdMailbox mailbox,
    required MailboxSync mailboxSync,
    ShareService? share,
  }) : _mailbox = mailbox,
       _mailboxSync = mailboxSync,
       _share = share,
       super(const AwayServerState());

  static const String _keySeparator = '#';

  final HouseholdMailbox _mailbox;
  final MailboxSync _mailboxSync;
  final ShareService? _share;

  /// Si hay un adaptador para enviar la guía.
  bool get canShare => _share != null;

  /// Lee el servidor guardado. Muestra sus datos aunque no valgan, para
  /// poder corregirlos.
  Future<void> load() async {
    final String address = await _mailbox.address() ?? '';
    if (isClosed) {
      return;
    }
    final int separator = address.indexOf(_keySeparator);
    emit(
      state.copyWith(
        phase: AwayServerPhase.editing,
        savedUrl: separator < 0 ? address : address.substring(0, separator),
        savedKey: separator < 0 ? '' : address.substring(separator + 1),
      ),
    );
  }

  /// Algún dato cambió: el problema anterior ya no cuenta.
  void edited() {
    if (state.failure != null) {
      emit(state.copyWith(failure: () => null));
    }
  }

  /// Comprueba el servidor y, si funciona, lo guarda. [url] y [key] ya son
  /// válidos (`SupabaseAddress.problemOfUrl` y `problemOfKey`).
  Future<void> checkAndSave({required String url, required String key}) =>
      _run(AwayServerResult.saved, () async {
        final String address = _encode(url, key);
        await _mailboxSync.check(address);
        if (!isClosed) {
          await _mailbox.setAddress(address);
        }
      });

  /// Lo guarda sin comprobarlo, si antes no respondió.
  Future<void> saveUnchecked({required String url, required String key}) =>
      _run(
        AwayServerResult.savedUnchecked,
        () => _mailbox.setAddress(_encode(url, key)),
      );

  /// El hogar deja de usar el servidor.
  Future<void> remove() =>
      _run(AwayServerResult.removed, () => _mailbox.setAddress(null));

  /// Abre la hoja de compartir del sistema con [guide].
  Future<void> shareGuide(String guide, {String? subject}) async =>
      _share?.shareText(guide, subject: subject);

  static String _encode(String url, String key) =>
      SupabaseAddress(url: url, publishableKey: key).encode();

  Future<void> _run(
    AwayServerResult result,
    Future<void> Function() action,
  ) async {
    if (state.phase != AwayServerPhase.editing) {
      return;
    }
    emit(state.copyWith(phase: AwayServerPhase.checking, failure: () => null));
    AwayServerFailure? failure;
    try {
      await action();
    } on SyncMailboxException catch (error) {
      failure = switch (error.failure) {
        MailboxFailure.unreachable => AwayServerFailure.unreachable,
        MailboxFailure.paused => AwayServerFailure.paused,
        MailboxFailure.full => AwayServerFailure.full,
        MailboxFailure.notFound => AwayServerFailure.notReady,
        MailboxFailure.denied => AwayServerFailure.keyRejected,
        MailboxFailure.closed => AwayServerFailure.generic,
      };
    } on Object {
      failure = AwayServerFailure.generic;
    }
    if (isClosed) {
      return;
    }
    emit(
      failure == null
          ? state.copyWith(phase: AwayServerPhase.done, result: result)
          : state.copyWith(
              phase: AwayServerPhase.editing,
              failure: () => failure,
              attempt: state.attempt + 1,
            ),
    );
  }
}
