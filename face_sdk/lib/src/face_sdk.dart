import 'dart:io';

import 'package:flutter/material.dart';

import 'config.dart';
import 'exceptions.dart';
import 'models/face_match_result.dart';
import 'models/liveness_result.dart';
import 'models/pose_result.dart';
import 'models/pose_step.dart';
import 'screens/activation_screen.dart';
import 'screens/face_matching_screen.dart';
import 'screens/liveness_scanner_screen.dart';
import 'screens/pose_estimation_screen.dart';
import 'services/anti_spoof_service.dart';
import 'services/face_embedding_service.dart';
import 'services/serial_validator.dart';
import 'services/still_face_service.dart';

/// Entry point Face SDK.
class FaceSdk {
  FaceSdk._(this.config, this._antiSpoof, this._embedding, this._activated);

  static FaceSdk? _instance;

  final FaceSdkConfig config;
  final AntiSpoofService _antiSpoof;
  final FaceEmbeddingService _embedding;
  bool _activated;

  /// true bila pengguna sudah memasukkan serial number yang benar di perangkat ini.
  bool get isActivated => _activated;

  static bool get isInitialized => _instance != null;

  static FaceSdk get instance {
    final i = _instance;
    if (i == null) {
      throw const FaceSdkException(FaceSdkError.notInitialized, 'Panggil FaceSdk.initialize terlebih dahulu');
    }
    return i;
  }

  /// Validasi serial number di kode lalu muat model AI ke memori. Panggil sekali di main() sebelum runApp().
  ///
  /// Serial number wajib di dua sisi:
  /// 1. Kode: [FaceSdkConfig.serialNumber] kosong/salah -> melempar [FaceSdkException]
  ///    kode [FaceSdkError.invalidSerialNumber].
  /// 2. HP: pengguna wajib memasukkan serial yang sama satu kali (lihat [ensureActivated]).
  static Future<void> initialize(FaceSdkConfig config) async {
    final serial = config.serialNumber.trim();
    if (serial.isEmpty) {
      throw const FaceSdkException(
          FaceSdkError.invalidSerialNumber, 'Serial number wajib diisi pada FaceSdkConfig(serialNumber: ...)');
    }
    if (!SerialValidator.isValid(serial)) {
      throw const FaceSdkException(FaceSdkError.invalidSerialNumber, 'Serial number anda salah');
    }
    final activated = await SerialValidator.isActivatedOnDevice(serial);
    final antiSpoof = await AntiSpoofService.load(config);
    final embedding = await FaceEmbeddingService.load(config);
    _instance?._antiSpoof.close();
    _instance?._embedding.close();
    _instance = FaceSdk._(config, antiSpoof, embedding, activated);
  }

  /// Pastikan pengguna sudah memasukkan serial number di HP. Bila belum, tampilkan layar
  /// input serial number (hanya sekali; setelah benar tersimpan di perangkat). Serial yang
  /// dimasukkan harus sama dengan [FaceSdkConfig.serialNumber]. Mengembalikan false bila
  /// pengguna menutup layar tanpa serial number yang benar.
  Future<bool> ensureActivated(BuildContext context) async {
    if (_activated) return true;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivationScreen(expectedSerial: config.serialNumber)),
    );
    _activated = ok == true;
    return _activated;
  }

  /// Liveness Detection. Null bila pengguna menutup layar.
  Future<LivenessResult?> startLiveness(BuildContext context) async {
    if (!await ensureActivated(context) || !context.mounted) return null;
    return Navigator.of(context).push<LivenessResult>(
      MaterialPageRoute(builder: (_) => LivenessScannerScreen(config: config, antiSpoof: _antiSpoof)),
    );
  }

  /// Pose Estimation. Null bila pengguna menutup layar.
  Future<PoseResult?> startPoseEstimation(
    BuildContext context, {
    List<PoseStep> steps = const [PoseStep.blink],
  }) async {
    assert(steps.isNotEmpty, 'steps tidak boleh kosong');
    if (!await ensureActivated(context) || !context.mounted) return null;
    return Navigator.of(context).push<PoseResult>(
      MaterialPageRoute(
        builder: (_) => PoseEstimationScreen(config: config, antiSpoof: _antiSpoof, steps: steps),
      ),
    );
  }

  /// Layar Face Matching 1:1. Bila [imageA]/[imageB] null, pengguna memilih dari galeri/kamera.
  Future<FaceMatchResult?> startFaceMatching(
    BuildContext context, {
    File? imageA,
    File? imageB,
  }) async {
    if (!await ensureActivated(context) || !context.mounted) return null;
    return Navigator.of(context).push<FaceMatchResult>(
      MaterialPageRoute(
        builder: (_) => FaceMatchingScreen(sdk: this, imageA: imageA, imageB: imageB),
      ),
    );
  }

  /// Bandingkan dua foto tanpa UI. Melempar [FaceSdkException] noFaceDetected bila tak ada wajah.
  Future<FaceMatchResult> matchFaces(File a, File b) async {
    if (!_activated) {
      throw const FaceSdkException(FaceSdkError.invalidSerialNumber, 'Serial number belum dimasukkan di perangkat ini');
    }
    final still = StillFaceService();
    try {
      final faceA = await still.cropFace(a);
      final faceB = await still.cropFace(b);
      final sim = FaceEmbeddingService.similarity(_embedding.embed(faceA), _embedding.embed(faceB));
      return FaceMatchResult(similarity: sim, isMatch: sim >= config.matchThreshold);
    } finally {
      await still.close();
    }
  }
}
