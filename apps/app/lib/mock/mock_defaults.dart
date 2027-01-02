/// Valores del ambiente mock.
abstract final class MockDefaults {
  /// Momento en que empieza: viernes 6 de noviembre de 2026.
  static final DateTime startAt = DateTime.utc(2026, 11, 6, 14);

  static const Duration hour = Duration(hours: 1);
  static const Duration day = Duration(days: 1);
  static const Duration week = Duration(days: 7);

  static const String deviceName = 'Teléfono mock';

  /// El único servidor que responde: dirección del proyecto y clave pública.
  static const String serverAddress =
      'https://mock.supabase.co#sb_publishable_mock';

  /// Semilla del cifrado simulado.
  static const int cipherSeed = 1;

  /// Código del taladro de los datos de ejemplo.
  static const String sampleCode = '2407507634277';
}

/// Textos del panel. No pasan por slang: es una herramienta de desarrollo que
/// no va en la app que se publica.
abstract final class MockTexts {
  static const String bar = 'MOCK';
  static const String controls = 'Controles';
  static const String restarting = 'Reabriendo la app…';
  static const String clock = 'Reloj (parado)';
  static const String addHour = '+1 hora';
  static const String addDay = '+1 día';
  static const String addWeek = '+1 semana';
  static const String scan = 'Escanear';
  static const String scanValue = 'Código';
  static const String scanHelp = 'Abre antes la pantalla del escáner';
  static const String scanQr = 'QR';
  static const String scanBarcode = 'Barras';
  static const String scanNfc = 'NFC';
  static const String scannerClosed = 'Ningún escáner abierto: no se leyó nada';
  static const String hardware = 'Teléfono';
  static const String cameraPermission = 'Permiso de cámara';
  static const String nfcAvailable = 'Tiene NFC';
  static const String shared = 'Compartido';
  static const String nothingShared = 'Nada todavía';
  static const String restart = 'Empezar de nuevo';
  static const String restartEmpty = 'Sin datos';
  static const String restartSample = 'Con datos de ejemplo';
}
