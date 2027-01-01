import 'dart:async';
import 'dart:convert';

import 'package:core_secrets/core_secrets.dart';
import 'package:core_sync/core_sync.dart';
import 'package:equatable/equatable.dart';

/// Guarda en el [SecretStore], por hogar, la dirección del buzón remoto y los
/// buzones que faltan por cerrar (sus tokens son secretos).
class MailboxStore {
  MailboxStore(this._secrets);

  final SecretStore _secrets;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  static String addressKeyFor(String householdId) =>
      'sync.household.$householdId.mailbox';

  static String closingKeyFor(String householdId) =>
      'sync.household.$householdId.mailbox.closing';

  /// Avisa cada vez que cambia la dirección de algún hogar.
  Stream<void> get changes => _changes.stream;

  /// Lo guardado para [householdId], o `null` si nunca se guardó nada.
  Future<MailboxSetting?> read(String householdId) async {
    final String? stored = await _secrets.read(addressKeyFor(householdId));
    return stored == null ? null : MailboxSetting.fromJson(jsonDecode(stored));
  }

  Future<void> save(String householdId, MailboxSetting setting) async {
    await _secrets.write(
      addressKeyFor(householdId),
      jsonEncode(setting.toJson()),
    );
    _changes.add(null);
  }

  /// Olvida la dirección y los cierres pendientes de [householdId].
  Future<void> delete(String householdId) async {
    await _secrets.delete(addressKeyFor(householdId));
    await _secrets.delete(closingKeyFor(householdId));
    _changes.add(null);
  }

  /// Buzones de [householdId] que hay que cerrar en cuanto haya conexión.
  Future<List<MailboxClosing>> closings(String householdId) async {
    final String? stored = await _secrets.read(closingKeyFor(householdId));
    return <MailboxClosing>[
      if (stored != null)
        for (final Object? item in jsonDecode(stored) as List<Object?>)
          MailboxClosing.fromJson(item),
    ];
  }

  Future<void> addClosing(String householdId, MailboxClosing closing) async =>
      _saveClosings(householdId, <MailboxClosing>[
        ...await closings(householdId),
        closing,
      ]);

  Future<void> removeClosing(
    String householdId,
    MailboxClosing closing,
  ) async => _saveClosings(
    householdId,
    (await closings(
      householdId,
    )).where((MailboxClosing other) => other != closing).toList(),
  );

  Future<void> _saveClosings(
    String householdId,
    List<MailboxClosing> closings,
  ) => closings.isEmpty
      ? _secrets.delete(closingKeyFor(householdId))
      : _secrets.write(
          closingKeyFor(householdId),
          jsonEncode(<Object?>[
            for (final MailboxClosing closing in closings) closing.toJson(),
          ]),
        );
}

/// Dirección del buzón de un hogar y cuándo se eligió.
class MailboxSetting extends Equatable {
  const MailboxSetting({this.address, this.hlc});

  factory MailboxSetting.fromJson(Object? source) {
    final Map<String, Object?> json = source! as Map<String, Object?>;
    final String? hlc = json['hlc'] as String?;
    return MailboxSetting(
      address: json['address'] as String?,
      hlc: hlc == null ? null : Hlc.parse(hlc),
    );
  }

  /// `null` si el hogar no usa buzón.
  final String? address;

  /// Marca del cambio que la fijó; `null` si llegó en una invitación, y
  /// entonces cualquier cambio sincronizado la sustituye.
  final Hlc? hlc;

  Map<String, Object?> toJson() => <String, Object?>{
    'address': address,
    'hlc': hlc?.encode(),
  };

  @override
  List<Object?> get props => <Object?>[address, hlc];
}

/// Un buzón que hay que cerrar: dónde está y con qué acceso.
class MailboxClosing extends Equatable {
  const MailboxClosing({required this.address, required this.access});

  factory MailboxClosing.fromJson(Object? source) {
    final Map<String, Object?> json = source! as Map<String, Object?>;
    return MailboxClosing(
      address: json['address']! as String,
      access: MailboxAccess(
        mailboxId: json['mailboxId']! as String,
        token: json['token']! as String,
      ),
    );
  }

  final String address;
  final MailboxAccess access;

  Map<String, Object?> toJson() => <String, Object?>{
    'address': address,
    'mailboxId': access.mailboxId,
    'token': access.token,
  };

  @override
  List<Object?> get props => <Object?>[address, access];
}
