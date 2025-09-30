# Face SDK

Plugin Flutter untuk **Liveness Detection**, **Face Matching 1:1**, dan **Pose Estimation**.

Face SDK menyediakan tiga kemampuan pengenalan wajah siap pakai. Pengembang cukup memanggil beberapa fungsi, sedangkan proses kamera, model AI, dan perhitungan skor ditangani oleh SDK.

![Flutter](https://img.shields.io/badge/Flutter-%E2%89%A5%203.35-02569B?logo=flutter)
![Dart](https://img.shields.io/badge/Dart-%E2%89%A5%203.0-0175C2?logo=dart)
![Android](https://img.shields.io/badge/Android-minSdk%2021-3DDC84?logo=android)
![iOS](https://img.shields.io/badge/iOS-%E2%89%A5%2012-000000?logo=apple)

---

## Daftar Isi

1. [Fitur Utama](#fitur-utama)
2. [Cara Kerja Singkat](#cara-kerja-singkat)
3. [Persyaratan Sistem](#persyaratan-sistem)
4. [Instalasi](#instalasi)
5. [Inisialisasi SDK](#inisialisasi-sdk)
6. [Liveness Detection](#liveness-detection)
7. [Pose Estimation](#pose-estimation)
8. [Face Matching 1:1](#face-matching-11)
9. [Contoh Alur Gabungan](#contoh-alur-gabungan)
10. [Konfigurasi](#konfigurasi)
11. [Penanganan Error](#penanganan-error)
12. [Pemecahan Masalah](#pemecahan-masalah)
13. [Catatan Keamanan](#catatan-keamanan)
14. [Struktur Project](#struktur-project)

---

## Fitur Utama

| Fitur | Fungsi |
|---|---|
| **Liveness Detection** | Memastikan wajah di depan kamera adalah orang asli, bukan foto, layar, atau video. Hasil: *Verified Real* atau *Spoof Detected*. |
| **Pose Estimation** | Memverifikasi pengguna melakukan instruksi gerakan secara langsung, misalnya mengedipkan mata, tersenyum, serta menghadap ke kanan atau ke kiri. Hasil: lolos atau *Spoof Detected*. |
| **Face Matching 1:1** | Membandingkan dua foto wajah untuk memastikan identitas yang sama. Hasil: persentase kemiripan dan status *Cocok* / *Tidak Cocok*. |

## Cara Kerja Singkat

Pada liveness detection, SDK menganalisis setiap frame kamera dengan model anti-spoofing dan menghitung skor dari beberapa frame terakhir (*rolling window*). Wajah dinyatakan asli bila skor mencapai ambang batas. Dengan cara ini pengguna tidak dapat lolos hanya dengan menunjukkan wajah asli sebentar lalu menggantinya dengan foto atau video.

---

## Persyaratan Sistem

| Komponen | Persyaratan |
|---|---|
| Flutter | 3.35 atau lebih baru |
| Dart | 3.0 atau lebih baru |
| Android | `minSdkVersion` 21 atau lebih tinggi |
| iOS | iOS 12 atau lebih tinggi |
| Perangkat | Kamera depan, disarankan RAM 2 GB ke atas |
| Izin | Akses kamera |
| Lisensi | Serial number Face SDK yang valid |

---

## Instalasi

### 1. Tambahkan dependensi

Tambahkan Face SDK pada `pubspec.yaml` aplikasi Anda, lalu jalankan `flutter pub get`.

```yaml
dependencies:
  flutter:
    sdk: flutter
  face_sdk:
    path: ../face_sdk
```

### 2. Sertakan model AI

Face SDK memerlukan dua berkas model TFLite. Letakkan pada folder `assets` **aplikasi** dan daftarkan di `pubspec.yaml`.

```yaml
flutter:
  assets:
    - assets/fas_model.tflite        # model anti-spoofing (liveness)
    - assets/mobilefacenet.tflite    # model face matching
```

> **Penting:** kedua berkas model harus selalu ikut dibundel pada build produksi. Bila model liveness tidak ditemukan, SDK melaporkan error inisialisasi dan tidak melanjutkan proses.

### 3. Konfigurasi Android

`android/app/src/main/AndroidManifest.xml` — tambahkan izin kamera:

```xml
<uses-permission android:name="android.permission.CAMERA"/>
```

`android/app/build.gradle` — pastikan `minSdkVersion` minimal 21 dan berkas `.tflite` tidak dikompres:

```groovy
android {
    defaultConfig { minSdkVersion 21 }
    aaptOptions { noCompress "tflite" }
}
```

### 4. Konfigurasi iOS

`ios/Runner/Info.plist` — tambahkan deskripsi penggunaan kamera:

```xml
<key>NSCameraUsageDescription</key>
<string>Kamera digunakan untuk verifikasi wajah</string>
```

---

## Inisialisasi SDK

Inisialisasi dilakukan **satu kali**, misalnya pada `main()` sebelum `runApp()`. Proses ini memvalidasi serial number lalu memuat model AI ke memori.

```dart
import 'package:flutter/material.dart';
import 'package:face_sdk/face_sdk.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await FaceSdk.initialize(
    const FaceSdkConfig(
      serialNumber: 'MASUKKAN-SERIAL-NUMBER-ANDA-DI-SINI', // wajib diisi
      livenessThreshold: 0.90,  // skor minimal agar dianggap asli (0.0 - 1.0)
      matchThreshold: 0.80,     // kemiripan minimal agar dianggap cocok
      livenessWindowSize: 5,    // jumlah frame untuk rata-rata skor
    ),
  );

  runApp(const MyApp());
}
```

### Serial number (wajib di kode dan di HP)

Serial number wajib dimasukkan di **dua sisi**:

1. **Kode (developer).** `serialNumber` wajib diisi pada `FaceSdkConfig`; tanpa parameter ini kode tidak dapat dikompilasi. Bila kosong atau salah, `FaceSdk.initialize` melempar `FaceSdkException` kode `invalidSerialNumber` (pesan **"Serial number anda salah"**, atau "Serial number wajib diisi" bila kosong).
2. **HP (pengguna).** Sebelum fitur pertama dipakai, SDK menampilkan layar input serial number **satu kali saja**. Serial yang dimasukkan harus valid **dan sama** dengan serial di kode. Bila benar, serial tersimpan di perangkat dan tidak diminta lagi. Bila salah, layar menampilkan **"Serial number anda salah"** dan fitur tidak dapat digunakan.

```dart
// Opsional: minta aktivasi di HP lebih awal (mis. saat aplikasi dibuka)
final ok = await FaceSdk.instance.ensureActivated(context);
if (!ok) { /* blokir aplikasi / tampilkan "Serial number anda salah" */ }

// Status aktivasi di perangkat ini
FaceSdk.instance.isActivated;
```

Bila inisialisasi gagal karena sebab lain (misalnya model tidak ditemukan), pesan penyebabnya tersedia pada `FaceSdkException`.

---

## Liveness Detection

Fitur ini membuka layar **Liveness Scanner**. Pengguna mengarahkan wajah ke dalam bingkai, lalu SDK menganalisis keaslian wajah secara berkelanjutan. Selama wajah belum ditemukan, layar menampilkan pesan *"Wajah tidak ditemukan"*. Setelah pemindaian selesai, SDK menampilkan layar **Scan Report**.

### Flash check (opsional, default nonaktif)

Bila `flashCheck: true`, saat wajah terdeteksi, layar Liveness Scanner dan Pose Estimation **berkedip putih dua kali** (sekitar 3 detik). SDK membandingkan kecerahan wajah saat layar putih dan saat layar gelap. Wajah asli di dekat HP ikut terang, sedangkan wajah yang ditampilkan di monitor atau layar HP lain hampir tidak berubah karena memancarkan cahayanya sendiri. Bila kecerahan wajah tidak naik cukup, hasilnya langsung **Spoof**.

Flash check **tidak cocok untuk tempat terang**: cahaya layar HP kalah oleh cahaya ruangan sehingga wajah asli bisa terbaca Spoof. Karena itu fitur ini nonaktif secara default. Bila diaktifkan, naikkan kecerahan layar HP dan gunakan di ruangan yang tidak terlalu terang. Ambang dapat disetel lewat `flashMinGain` dan `flashMinContrast`; dengan `debug: true`, log `[FaceSdk] flash faceGain=... bgGain=...` menampilkan nilai yang terukur.

### Cara pemakaian

```dart
Future<void> cekLiveness(BuildContext context) async {
  final LivenessResult? hasil = await FaceSdk.instance.startLiveness(context);

  if (hasil == null) return; // pengguna menutup layar

  if (hasil.isReal) {
    debugPrint('Verified Real, skor: ${hasil.score}');
  } else {
    debugPrint('Spoof Detected, skor: ${hasil.score}');
  }
}
```

### Hasil `LivenessResult`

| Properti | Tipe | Keterangan |
|---|---|---|
| `isReal` | `bool` | `true` bila wajah dinyatakan asli |
| `score` | `double` | Skor keyakinan AI, 0.0 sampai 1.0 (ditampilkan dalam persen) |
| `capturedImage` | `File?` | Foto wajah pada saat verifikasi berhasil |

---

## Pose Estimation

Pose Estimation meminta pengguna melakukan gerakan tertentu secara langsung. Setiap gerakan ditampilkan sebagai satu langkah pada indikator di bagian atas layar. Pada saat yang sama, liveness tetap diperiksa di setiap frame sehingga foto atau video tidak dapat dipakai untuk melewati tahap ini.

### Jenis gerakan

| Konstanta | Instruksi untuk pengguna |
|---|---|
| `PoseStep.blink` | Kedipkan kedua mata Anda |
| `PoseStep.smile` | Tersenyumlah |
| `PoseStep.turnRight` | Hadapkan wajah Anda ke kanan |
| `PoseStep.turnLeft` | Hadapkan wajah Anda ke kiri |

### Cara pemakaian

```dart
Future<void> cekPose(BuildContext context) async {
  final PoseResult? hasil = await FaceSdk.instance.startPoseEstimation(
    context,
    steps: [                 // urutan gerakan
      PoseStep.blink,
      PoseStep.smile,
      PoseStep.turnRight,    // hadap ke kanan
      PoseStep.turnLeft,     // hadap ke kiri
    ],
  );

  if (hasil == null) return;

  if (hasil.passed) {
    debugPrint('Pose lolos, skor liveness: ${hasil.livenessScore}');
  } else {
    debugPrint('Spoof Detected');
  }
}
```

### Hasil `PoseResult`

| Properti | Tipe | Keterangan |
|---|---|---|
| `passed` | `bool` | `true` bila semua gerakan selesai dan wajah terverifikasi asli |
| `livenessScore` | `double` | Skor liveness selama gerakan berlangsung |
| `capturedImage` | `File?` | Foto wajah pada saat gerakan terakhir selesai |

> Bila skor liveness turun di bawah ambang batas di tengah proses, seluruh progres gerakan direset dan pengguna diminta mengulang dari awal.

---

## Face Matching 1:1

Membandingkan dua foto wajah dan menghitung tingkat kemiripan. Cocok untuk memastikan foto yang baru diambil sama dengan foto referensi. Sumber setiap foto dapat berasal dari galeri atau langsung dari kamera.

### Cara pemakaian

Dengan layar bawaan SDK:

```dart
await FaceSdk.instance.startFaceMatching(
  context,
  imageA: File(pathFotoReferensi),
  imageB: File(pathFotoBaru),
);
```

Tanpa antarmuka (langsung mendapatkan hasil):

```dart
final FaceMatchResult hasil = await FaceSdk.instance.matchFaces(fotoA, fotoB);
```

### Hasil `FaceMatchResult`

| Properti | Tipe | Keterangan |
|---|---|---|
| `similarity` | `double` | Tingkat kemiripan 0.0 sampai 1.0 (contoh `0.93` = 93,0%) |
| `isMatch` | `bool` | `true` bila `similarity >= matchThreshold` |
| `faceFoundA` / `faceFoundB` | `bool` | Menandakan wajah terdeteksi pada masing-masing foto |

Bila salah satu foto tidak memuat wajah, SDK melempar `FaceSdkException` dengan kode `noFaceDetected`.

---

## Contoh Alur Gabungan

Menjalankan ketiga fitur secara berurutan: pengguna harus lolos liveness dan pose estimation, lalu fotonya dicocokkan dengan foto referensi.

```dart
Future<bool> verifikasiWajah(BuildContext context, File fotoReferensi) async {
  // 1. Liveness
  final liveness = await FaceSdk.instance.startLiveness(context);
  if (liveness == null || !liveness.isReal) return false;

  // 2. Pose estimation
  final pose = await FaceSdk.instance.startPoseEstimation(
    context,
    steps: [PoseStep.blink],
  );
  if (pose == null || !pose.passed || pose.capturedImage == null) return false;

  // 3. Face matching 1:1
  final match = await FaceSdk.instance.matchFaces(
    fotoReferensi,
    pose.capturedImage!,
  );

  return match.isMatch;
}
```

---

## Konfigurasi

Seluruh parameter diatur melalui `FaceSdkConfig` saat inisialisasi.

| Parameter | Default | Keterangan |
|---|---|---|
| `serialNumber` | — (wajib) | Serial number lisensi. Bila kosong/salah, `initialize` melempar `invalidSerialNumber`. Pengguna di HP juga wajib memasukkan serial yang sama satu kali. |
| `livenessThreshold` | `0.90` | Skor rata-rata minimal agar wajah dianggap asli. Naikkan untuk keamanan lebih ketat. |
| `matchThreshold` | `0.80` | Kemiripan minimal agar dua wajah dianggap cocok. Skala kemiripan = (1 + cosine) / 2, sehingga 0.80 setara cosine 0.60. |
| `livenessWindowSize` | `5` | Jumlah frame terakhir yang dirata-ratakan untuk skor liveness. |
| `minFaceRatio` | `0.28` | Ukuran minimal wajah terhadap frame. Wajah yang terlalu jauh diminta mendekat. |
| `sessionTimeout` | `5 menit` | Batas waktu satu sesi pemindaian. |

Parameter lanjutan (opsional):

| Parameter | Default | Keterangan |
|---|---|---|
| `livenessMaxFrames` | `40` | Jumlah frame berwajah maksimum sebelum liveness dinyatakan *Spoof*. |
| `livenessRealClassIndex` | `1` | Indeks kelas "asli" pada output model anti-spoofing (bila output ≥ 2 kelas). |
| `invertTurnDirection` | `false` | Membalik arah deteksi hadap kanan/kiri bila terbalik pada perangkat tertentu. |
| `flashCheck` | `false` | Aktifkan flash check (layar berkedip putih) di Liveness Scanner dan Pose Estimation. |
| `flashMinGain` | `0.025` | Kenaikan kecerahan wajah minimal saat layar putih (0.025 = +2,5%) agar dianggap asli. |
| `flashMinContrast` | `0.02` | Selisih minimal kenaikan kecerahan wajah dibanding latar di sekitarnya. |
| `livenessModelAsset` | `assets/fas_model.tflite` | Lokasi asset model liveness. |
| `matchModelAsset` | `assets/mobilefacenet.tflite` | Lokasi asset model face matching. |

---

## Penanganan Error

```dart
try {
  final hasil = await FaceSdk.instance.matchFaces(fotoA, fotoB);
  // gunakan hasil
} on FaceSdkException catch (e) {
  switch (e.code) {
    case FaceSdkError.invalidSerialNumber: /* serial number kosong / tidak valid */ break;
    case FaceSdkError.notInitialized:      /* panggil FaceSdk.initialize dulu */ break;
    case FaceSdkError.cameraDenied:        /* izin kamera ditolak */ break;
    case FaceSdkError.noFaceDetected:      /* wajah tidak ditemukan pada foto */ break;
    case FaceSdkError.modelLoadFailed:     /* model .tflite tidak ditemukan */ break;
  }
}
```

| Kode Error | Penyebab dan Solusi |
|---|---|
| `invalidSerialNumber` | Serial number salah, atau fitur dipanggil sebelum aktivasi. Masukkan serial number yang benar. |
| `notInitialized` | `FaceSdk.initialize` belum dipanggil. Panggil pada `main()`. |
| `cameraDenied` | Pengguna menolak izin kamera. Arahkan ke pengaturan aplikasi. |
| `noFaceDetected` | Tidak ada wajah pada foto/frame. Pastikan wajah terlihat jelas. |
| `modelLoadFailed` | Berkas model tidak ada atau tidak terdaftar di `assets`. |

---

## Pemecahan Masalah

| Masalah | Solusi |
|---|---|
| Wajah asli terus dinyatakan *Spoof* | Perbaiki pencahayaan, hindari cahaya belakang, bersihkan lensa kamera, dan jaga jarak sekitar satu lengan. |
| Pesan "Dekatkan wajah ke kamera" | Dekatkan wajah hingga memenuhi bingkai. |
| Tertulis "Wajah tidak ditemukan" | Pastikan hanya satu wajah di depan kamera dan wajah tidak tertutup masker atau kacamata gelap. |
| Aplikasi gagal saat dibuka (model) | Periksa `pubspec.yaml` dan pastikan `fas_model.tflite` serta `mobilefacenet.tflite` terdaftar. |
| Kemiripan rendah pada orang yang sama | Gunakan foto referensi yang jelas, menghadap depan, dan cahaya merata. |
| Arah hadap kanan/kiri terbalik | Setel `invertTurnDirection: true` pada `FaceSdkConfig`. |

---

## Catatan Keamanan

- Selalu sertakan model liveness pada build produksi; tanpa model tersebut perlindungan terhadap foto dan video tidak berfungsi.
- Jaga kerahasiaan serial number dan jangan membagikannya di repositori publik.
- Jangan menyimpan atau mengirim foto wajah tanpa persetujuan pengguna, dan lindungi data tersebut sesuai kebijakan perlindungan data pribadi.
- Lakukan pengujian dengan foto cetak, layar ponsel, dan video untuk memastikan ambang batas sesuai kebutuhan.

---

## Struktur Project

```
face_sdk/
├── pubspec.yaml
├── lib/
│   ├── face_sdk.dart            # API publik
│   └── src/
│       ├── face_sdk.dart        # FaceSdk: initialize, startLiveness, startPoseEstimation,
│       │                        #          startFaceMatching, matchFaces
│       ├── config.dart          # FaceSdkConfig
│       ├── exceptions.dart      # FaceSdkException, FaceSdkError
│       ├── models/              # LivenessResult, PoseResult, PoseStep, FaceMatchResult
│       ├── services/            # anti-spoofing, embedding, kamera, validasi serial number
│       ├── screens/             # Liveness Scanner, Pose Estimation, Face Matching, Scan Report
│       └── widgets/
└── test/
```

---

**Face SDK** — Versi 1.0.0
