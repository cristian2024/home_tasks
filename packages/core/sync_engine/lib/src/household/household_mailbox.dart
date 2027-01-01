import 'package:core_sync/core_sync.dart';

import '../engine/local_recorder.dart';
import '../sync_engine_exception.dart';
import 'household_service.dart';
import 'mailbox_store.dart';

/// Dirección del buzón remoto del hogar: la elige el creador y llega a los
/// demás como un cambio más que se sincroniza, o en la invitación.
class HouseholdMailbox {
  HouseholdMailbox({
    required HouseholdService households,
    required ChangeLog log,
    required LocalRecorder recorder,
    required HlcClock hlcClock,
    SyncMailboxConnector? connector,
  }) : _households = households,
       _log = log,
       _recorder = recorder,
       _hlcClock = hlcClock,
       _connector = connector;

  /// Colección del motor con los datos del hogar: el id de la entidad es el
  /// del hogar y el campo [addressField], la dirección (`null` si no hay).
  static const String collection = 'sync.household';
  static const String addressField = 'mailboxAddress';

  final HouseholdService _households;
  final ChangeLog _log;
  final LocalRecorder _recorder;
  final HlcClock _hlcClock;
  final SyncMailboxConnector? _connector;

  MailboxStore get _store => _households.mailboxes;

  /// Si quien compone eligió un adaptador de buzón.
  bool get isSupported => _connector != null;

  /// Dirección del buzón del hogar actual, o `null` si no hay.
  ///
  /// La primera vez la busca también entre los cambios ya guardados: pudo
  /// llegar cuando este dispositivo tenía una versión que no la entendía.
  Future<String?> address() async {
    final Household? household = await _households.current();
    if (household == null) {
      return null;
    }
    final MailboxSetting? stored = await _store.read(household.id);
    if (stored != null) {
      return stored.address;
    }
    final MailboxSetting found = await _findInLog(household);
    await _store.save(household.id, found);
    return found.address;
  }

  /// Emite la dirección cada vez que puede haber cambiado, no al escuchar.
  /// Puede repetir la misma.
  Stream<String?> watchAddress() => _store.changes.asyncMap((_) => address());

  /// Elige la dirección del buzón del hogar; `null` o vacía para dejar de
  /// usarlo. Los demás dispositivos la reciben al sincronizar.
  ///
  /// Lanza [FormatException] si el adaptador no la entiende,
  /// [NotInHouseholdException] sin hogar y [NotHouseholdCreatorException] si
  /// este dispositivo no lo creó.
  Future<void> setAddress(String? address) async {
    final Household? household = await _households.current();
    if (household == null) {
      throw const NotInHouseholdException();
    }
    if (!household.isCreator(_hlcClock.deviceId)) {
      throw const NotHouseholdCreatorException();
    }
    final String trimmed = address?.trim() ?? '';
    final String? chosen = trimmed.isEmpty ? null : trimmed;
    if (chosen != null) {
      connect(chosen);
    }
    if (chosen == await this.address()) {
      return;
    }
    final ChangeRecord record = await _recorder.record(
      collection,
      household.id,
      <FieldChange>[ValueChange(addressField, chosen)],
    );
    await _store.save(
      household.id,
      MailboxSetting(address: chosen, hlc: record.hlc),
    );
  }

  /// El buzón que hay en [address]. Lanza [FormatException] si no es una
  /// dirección válida y [StateError] sin adaptador.
  SyncMailbox connect(String address) {
    final SyncMailboxConnector? connector = _connector;
    if (connector == null) {
      throw StateError('Ningún adaptador registró SyncMailboxConnector');
    }
    return connector.connect(address);
  }

  /// Adopta la dirección más nueva de [records], si alguno la trae. Solo
  /// cuentan los del creador de este hogar.
  Future<void> applyRemote(List<ChangeRecord> records) async {
    final Household? household = await _households.current();
    if (household == null) {
      return;
    }
    final MailboxSetting? current = await _store.read(household.id);
    final MailboxSetting? newest = _newest(household, records);
    final Hlc? currentHlc = current?.hlc;
    if (newest != null &&
        (currentHlc == null || newest.hlc!.isAfter(currentHlc))) {
      await _store.save(household.id, newest);
    }
  }

  Future<MailboxSetting> _findInLog(Household household) async {
    final String creator = household.creatorDeviceId;
    final VersionVector vector = await _log.vector();
    final VersionVector allButCreator = VersionVector(<String, int>{
      for (final MapEntry<String, int> entry in vector.seqs.entries)
        if (entry.key != creator) entry.key: entry.value,
    });
    return _newest(household, await _log.missingFor(allButCreator)) ??
        const MailboxSetting();
  }

  static MailboxSetting? _newest(
    Household household,
    List<ChangeRecord> records,
  ) {
    MailboxSetting? newest;
    for (final ChangeRecord record in records) {
      if (record.collection != collection ||
          record.entityId != household.id ||
          record.deviceId != household.creatorDeviceId) {
        continue;
      }
      for (final ValueChange change
          in record.changes.whereType<ValueChange>()) {
        final Object? value = change.value;
        if (change.field == addressField &&
            (value == null || value is String) &&
            (newest == null || record.hlc.isAfter(newest.hlc!))) {
          newest = MailboxSetting(address: value as String?, hlc: record.hlc);
        }
      }
    }
    return newest;
  }
}
