/// Cara menormalkan piksel sebelum masuk model liveness.
enum LivenessNormalization {
  /// 0.0 .. 1.0
  zeroToOne,

  /// -1.0 .. 1.0
  minusOneToOne,

  /// 0 .. 255 apa adanya
  raw255,
}

/// Konfigurasi Face SDK (lihat Bab 9 manual book).
class FaceSdkConfig {
  const FaceSdkConfig({
    required this.serialNumber,
    this.livenessThreshold = 0.90,
    this.matchThreshold = 0.80,
    this.livenessWindowSize = 5,
    this.minFaceRatio = 0.28,
    this.sessionTimeout = const Duration(minutes: 5),
    this.livenessMaxFrames = 40,
    this.livenessRealClassIndex = 1,
    this.invertTurnDirection = false,
    this.poseLivenessThreshold = 0.70,
    this.livenessNormalization = LivenessNormalization.raw255,
    this.livenessBgr = true,
    this.livenessCropScale = 4.0,
    this.flashCheck = false,
    this.flashMinGain = 0.025,
    this.flashMinContrast = 0.02,
    this.debug = false,
    this.livenessModelAsset = 'assets/fas_model.tflite',
    this.matchModelAsset = 'assets/mobilefacenet.tflite',
  })  : assert(livenessThreshold >= 0 && livenessThreshold <= 1),
        assert(matchThreshold >= 0 && matchThreshold <= 1),
        assert(livenessWindowSize > 0);

  /// Serial number lisensi Face SDK (wajib).
  /// Bila kosong atau salah, [FaceSdk.initialize] melempar [FaceSdkException]
  /// dengan kode [FaceSdkError.invalidSerialNumber] dan seluruh fitur tidak dapat dipakai.
  final String serialNumber;

  /// Skor rata-rata minimal agar wajah dianggap asli (0.0 - 1.0).
  final double livenessThreshold;

  /// Kemiripan minimal agar dua wajah dianggap cocok.
  final double matchThreshold;

  /// Jumlah frame terakhir yang dirata-ratakan untuk skor liveness.
  final int livenessWindowSize;

  /// Ukuran minimal wajah terhadap frame (tinggi wajah / tinggi frame).
  final double minFaceRatio;

  /// Batas waktu satu sesi pemindaian.
  final Duration sessionTimeout;

  /// Jumlah frame berwajah maksimum sebelum liveness dinyatakan Spoof.
  final int livenessMaxFrames;

  /// Indeks kelas "real" pada output model anti-spoofing bila outputnya >= 2 kelas.
  final int livenessRealClassIndex;

  /// Balik arah deteksi hadap kanan/kiri (bergantung model kamera/perangkat).
  final bool invertTurnDirection;

  /// Ambang rata-rata liveness selama sesi pose estimation (lebih longgar dari
  /// [livenessThreshold] karena kepala bergerak). Dinilai di akhir, bukan mereset di tengah.
  final double poseLivenessThreshold;

  /// Normalisasi input model anti-spoofing (sesuaikan dengan cara model dilatih).
  /// fas_model.tflite (MiniFASNet) dilatih dengan piksel mentah 0..255, jadi defaultnya [LivenessNormalization.raw255].
  final LivenessNormalization livenessNormalization;

  /// true bila model memakai urutan kanal BGR. MiniFASNet dilatih dengan gambar OpenCV (BGR).
  final bool livenessBgr;

  /// Skala crop wajah untuk model liveness, relatif terhadap kotak wajah (4.0 = 4x lebar & tinggi kotak).
  /// MiniFASNetV1SE dilatih dengan skala 4.0; MiniFASNetV2 dengan 2.7.
  final double livenessCropScale;

  /// Flash check di layar liveness & pose estimation: layar berkedip putih saat wajah terdeteksi,
  /// lalu kecerahan wajah saat layar putih dibandingkan dengan saat layar gelap.
  /// Wajah asli ikut terang; gambar wajah di monitor hampir tidak berubah.
  /// Default false: di tempat terang cahaya layar kalah oleh cahaya ruangan sehingga wajah asli
  /// bisa terbaca spoof. Aktifkan hanya untuk ruangan yang tidak terlalu terang.
  final bool flashCheck;

  /// Kenaikan kecerahan wajah minimal saat layar putih (0.025 = +2,5%) agar dianggap wajah asli.
  /// Hasil uji wajah asli di ruangan terang: +3,6% s.d. +9,1%; latar sekitar 0%.
  final double flashMinGain;

  /// Selisih minimal kenaikan kecerahan wajah dibanding latar (wajah asli dekat HP, latar jauh;
  /// pada monitor keduanya berada di bidang yang sama).
  final double flashMinContrast;

  /// Mode debug: cetak output mentah model ke log dan tampilkan potongan wajah di layar liveness.
  final bool debug;

  /// Path asset model (relatif terhadap assets aplikasi).
  final String livenessModelAsset;
  final String matchModelAsset;
}
