import 'package:face_sdk/face_sdk.dart';
import 'package:face_sdk/src/services/serial_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default config sesuai manual book', () {
    const c = FaceSdkConfig(
      serialNumber: 'MASUKKAN-SERIAL-NUMBER-ANDA-DI-SINI',
    );
    expect(c.livenessThreshold, 0.90);
    expect(c.matchThreshold, 0.80);
    expect(c.livenessWindowSize, 5);
    expect(c.minFaceRatio, 0.28);
    expect(c.sessionTimeout, const Duration(minutes: 5));
  });

  test('FaceSdk.instance sebelum initialize melempar notInitialized', () {
    expect(
      () => FaceSdk.instance,
      throwsA(
        isA<FaceSdkException>().having(
          (e) => e.code,
          'code',
          FaceSdkError.notInitialized,
        ),
      ),
    );
  });

  test('serial number salah ditolak saat initialize', () {
    for (final sn in [
      '',
      '   ',
      'MASUKKAN-SERIAL-NUMBER-ANDA-DI-SINI',
      'bukan serial',
      'SALAH',
    ]) {
      expect(
        FaceSdk.initialize(FaceSdkConfig(serialNumber: sn)),
        throwsA(
          isA<FaceSdkException>().having(
            (e) => e.code,
            'code',
            FaceSdkError.invalidSerialNumber,
          ),
        ),
      );
    }
  });
}
