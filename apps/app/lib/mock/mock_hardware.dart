import 'package:core_di/core_di.dart';
import 'package:core_hardware/core_hardware.dart';
import 'package:core_hardware/testing.dart';

/// Cámara, NFC y permisos simulados, que se controlan desde fuera.
///
/// Sobrevive a los reinicios de la app: los permisos y el NFC siguen como se
/// dejaron.
class MockHardware implements DependencyModule {
  final FakeHardwarePermissions permissions = FakeHardwarePermissions();
  final List<FakeIdentifierScanner> _scanners = <FakeIdentifierScanner>[];

  bool nfcAvailable = true;
  ScanType _cameraType = ScanType.qr;

  bool get cameraGranted =>
      permissions.status == HardwarePermissionStatus.granted;

  set cameraGranted(bool granted) => permissions.status = granted
      ? HardwarePermissionStatus.granted
      : HardwarePermissionStatus.denied;

  @override
  Future<void> register(ServiceLocator services) async => services
    ..registerFactory<CameraIdentifierScanner>(
      () => _track<_MockCameraScanner>(_MockCameraScanner(this)),
    )
    ..registerFactory<NfcIdentifierScanner>(
      () => _track<FakeNfcScanner>(
        FakeNfcScanner(
          hardwareStatus: nfcAvailable
              ? HardwareStatus.available
              : HardwareStatus.unsupported,
        ),
      ),
    )
    ..registerSingleton<HardwarePermissions>(permissions);

  /// Lee [value] como [type] en el escáner abierto. Devuelve `false` si no
  /// hay ninguno de ese tipo leyendo.
  bool scan(String value, ScanType type) {
    final FakeIdentifierScanner? scanner = _scanners
        .where(
          (FakeIdentifierScanner scanner) =>
              scanner.isScanning &&
              (scanner is NfcIdentifierScanner) == (type == ScanType.nfc),
        )
        .lastOrNull;
    if (type != ScanType.nfc) {
      _cameraType = type;
    }
    scanner?.emit(value);
    return scanner != null;
  }

  T _track<T extends FakeIdentifierScanner>(T scanner) {
    _scanners
      ..removeWhere((FakeIdentifierScanner other) => other.isDisposed)
      ..add(scanner);
    return scanner;
  }
}

/// Una misma cámara lee QR y códigos de barras: el tipo es el de la última
/// lectura pedida.
class _MockCameraScanner extends FakeCameraScanner {
  _MockCameraScanner(this._hardware);

  final MockHardware _hardware;

  @override
  Stream<PhysicalScanResult> get scanStream => super.scanStream.map(
    (PhysicalScanResult result) => PhysicalScanResult(
      rawValue: result.rawValue,
      type: _hardware._cameraType,
      scannedAt: result.scannedAt,
    ),
  );
}
