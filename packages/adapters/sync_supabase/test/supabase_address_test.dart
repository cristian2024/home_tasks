import 'dart:convert';

import 'package:sync_supabase/sync_supabase.dart';
import 'package:test/test.dart';

const String _url = 'https://abc.supabase.co';
const String _key = 'sb_publishable_abc-123_x';

String _legacyKey(Object? claims) => <String>[
  'eyJhbGciOiJIUzI1NiJ9',
  base64Url.encode(utf8.encode(jsonEncode(claims))).replaceAll('=', ''),
  'firma',
].join('.');

void main() {
  test('lee lo que escribe', () {
    final SupabaseAddress address = SupabaseAddress(
      url: ' $_url/ ',
      publishableKey: ' $_key ',
    );

    expect(address.encode(), '$_url#$_key');
    expect(SupabaseAddress.parse(address.encode()), address);
    expect(address.restUrl, Uri.parse('$_url/rest/v1'));
  });

  test('admite la dirección de la API de datos', () {
    expect(
      SupabaseAddress(url: '$_url/rest/v1/', publishableKey: _key).encode(),
      '$_url#$_key',
    );
  });

  test('http solo vale para este mismo equipo', () {
    expect(
      SupabaseAddress.parse('http://localhost:54321#$_key').restUrl,
      Uri.parse('http://localhost:54321/rest/v1'),
    );
    expect(
      () => SupabaseAddress.parse('http://abc.supabase.co#$_key'),
      throwsFormatException,
    );
  });

  test('rechaza una dirección que no lo es', () {
    for (final String url in <String>[
      '',
      'abc.supabase.co',
      'ftp://abc.supabase.co',
      'https://',
      'https://usuario:clave@abc.supabase.co',
      '$_url?a=1',
      'https://[',
      'https://supabase.com/dashboard/project/abc',
      'https://www.supabase.com',
    ]) {
      expect(
        () => SupabaseAddress.parse('$url#$_key'),
        throwsFormatException,
        reason: url,
      );
    }
    expect(
      () => SupabaseAddress(url: '$_url#otra', publishableKey: _key),
      throwsFormatException,
    );
  });

  test('solo rechaza la web de Supabase, no un nombre parecido', () {
    expect(SupabaseAddress.problemOfUrl('https://mi-supabase.com'), isNull);
  });

  test('dice qué falla en cada dato', () {
    expect(SupabaseAddress.problemOfUrl(_url), isNull);
    expect(
      SupabaseAddress.problemOfUrl('abc'),
      SupabaseAddressProblem.invalidUrl,
    );
    expect(SupabaseAddress.problemOfKey(_key), isNull);
    expect(SupabaseAddress.problemOfKey(''), SupabaseAddressProblem.invalidKey);
    expect(
      SupabaseAddress.problemOfKey('sb_secret_abc123'),
      SupabaseAddressProblem.secretKey,
    );
  });

  test('exige la clave', () {
    for (final String text in <String>[_url, '$_url#', '$_url#con espacios']) {
      expect(
        () => SupabaseAddress.parse(text),
        throwsFormatException,
        reason: text,
      );
    }
  });

  test('rechaza una clave secreta, sin repetirla en el error', () {
    for (final String secret in <String>[
      'sb_secret_abc123',
      _legacyKey(<String, Object?>{'role': 'service_role'}),
    ]) {
      expect(
        () => SupabaseAddress.parse('$_url#$secret'),
        throwsA(
          isA<FormatException>().having(
            (FormatException error) => '$error',
            'texto',
            allOf(contains('secreta'), isNot(contains(secret))),
          ),
        ),
      );
    }
  });

  test('admite una clave pública antigua y una con puntos que no es JWT', () {
    for (final String key in <String>[
      _legacyKey(<String, Object?>{'role': 'anon'}),
      _legacyKey(<String>['lista']),
      'a.b.c',
    ]) {
      expect(SupabaseAddress.parse('$_url#$key').publishableKey, key);
    }
  });

  test('no muestra la clave al imprimirse', () {
    expect('${SupabaseAddress.parse('$_url#$_key')}', isNot(contains(_key)));
  });
}
