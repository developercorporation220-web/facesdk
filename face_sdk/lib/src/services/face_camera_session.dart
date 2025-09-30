import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

import '../exceptions.dart';
import 'camera_image_utils.dart';

class FrameAnalysis {
  const FrameAnalysis({
    required this.faceCount,
    required this.capturedAt,
    this.face,
    this.faceCrop,
    this.frameHeight = 0,
    this.faceLuma,
    this.backgroundLuma,
  });

  final int faceCount;

  /// Waktu frame diterima dari kamera (untuk flash check).
  final DateTime capturedAt;
  final Face? face;
  final img.Image? faceCrop;
  final double frameHeight;

  /// Kecerahan rata-rata tengah wajah dan latar (0..255), diisi bila [faceCrop] ada.
  final double? faceLuma, backgroundLuma;

  bool get hasSingleFace => faceCount == 1 && face != null;
  double get faceRatio =>
      (face == null || frameHeight == 0) ? 0 : face!.boundingBox.height / frameHeight;
}

/// Mengelola kamera depan + deteksi wajah ML Kit per frame (throttled).
class FaceCameraSession {
  FaceCameraSession({required this.minFaceRatio, this.cropScale = 4.0, this.interval = const Duration(milliseconds: 150)});

  final double minFaceRatio;
  final double cropScale;
  final Duration interval;

  CameraController? controller;
  late final FaceDetector _detector = FaceDetector(
    options: FaceDetectorOptions(enableClassification: true, performanceMode: FaceDetectorMode.fast),
  );
  bool _busy = false, _streaming = false, _disposed = false;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  /// Selesai saat sesi kamera terakhir benar-benar dilepas. Sesi baru menunggu ini dulu,
  /// karena kamera depan tidak bisa dibuka dua kali sekaligus (mis. liveness -> pose di alur gabungan).
  static Future<void> _releasing = Future.value();
  Future<void>? _disposeFuture;

  Future<void> start(void Function(FrameAnalysis analysis) onFrame) async {
    await _releasing;
    if (_disposed) return;
    try {
      final cameras = await availableCameras();
      final cam = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final c = CameraController(
        cam,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      controller = c;
      await c.initialize();
      if (_disposed) return;
      _streaming = true;
      await c.startImageStream((image) async {
        final now = DateTime.now();
        if (_busy || _disposed || now.difference(_last) < interval) return;
        _busy = true;
        _last = now;
        try {
          final result = await _analyze(image, cam.sensorOrientation, now);
          if (!_disposed && result != null) onFrame(result);
        } catch (e) {
          debugPrint('FaceSdk frame error: $e');
        } finally {
          _busy = false;
        }
      });
    } on CameraException catch (e) {
      if (e.code.contains('AccessDenied') || e.code.contains('Permission')) {
        throw const FaceSdkException(FaceSdkError.cameraDenied, 'Izin kamera ditolak');
      }
      rethrow;
    }
  }

  Future<FrameAnalysis?> _analyze(CameraImage image, int sensorOrientation, DateTime capturedAt) async {
    final input = CameraImageUtils.toInputImage(image, sensorOrientation);
    if (input == null) return null;
    final faces = await _detector.processImage(input);
    if (faces.length != 1) return FrameAnalysis(faceCount: faces.length, capturedAt: capturedAt);

    final face = faces.first;
    final rotated = sensorOrientation % 180 != 0;
    final frameHeight = (rotated ? image.width : image.height).toDouble();
    final base = FrameAnalysis(faceCount: 1, capturedAt: capturedAt, face: face, frameHeight: frameHeight);
    if (base.faceRatio < minFaceRatio) return base; // terlalu jauh, tidak perlu crop

    final rgb = CameraImageUtils.toUprightRgb(image, sensorOrientation);
    final crop = CameraImageUtils.cropForLiveness(rgb, face.boundingBox, scale: cropScale);
    final (faceLuma, backgroundLuma) = CameraImageUtils.faceAndBackgroundLuma(rgb, face.boundingBox);
    return FrameAnalysis(
      faceCount: 1,
      capturedAt: capturedAt,
      face: face,
      faceCrop: crop,
      frameHeight: frameHeight,
      faceLuma: faceLuma,
      backgroundLuma: backgroundLuma,
    );
  }

  /// Kunci/lepas exposure kamera (dipakai flash check). Diabaikan bila perangkat tidak mendukung.
  Future<void> lockExposure(bool locked) async {
    final c = controller;
    if (c == null || !c.value.isInitialized || _disposed) return;
    try {
      await c.setExposureMode(locked ? ExposureMode.locked : ExposureMode.auto);
    } catch (e) {
      if (!_disposed) debugPrint('FaceSdk exposure lock tidak didukung: $e');
    }
  }

  Future<void> stopStream() async {
    final c = controller;
    if (c != null && _streaming && c.value.isStreamingImages) {
      _streaming = false;
      await c.stopImageStream();
    }
  }

  /// Ambil foto (menghentikan stream terlebih dahulu).
  Future<File?> capture() async {
    final c = controller;
    if (c == null || !c.value.isInitialized) return null;
    try {
      await stopStream();
      final f = await c.takePicture();
      return File(f.path);
    } catch (e) {
      debugPrint('FaceSdk capture error: $e');
      return null;
    }
  }

  /// Lepas kamera & detektor. Aman dipanggil berkali-kali; panggilan berikutnya menunggu yang pertama.
  Future<void> dispose() => _disposeFuture ??= _release();

  Future<void> _release() async {
    _disposed = true;
    final c = controller;
    controller = null; // preview langsung berhenti memakai controller ini
    final done = () async {
      try {
        if (c != null && _streaming && c.value.isStreamingImages) await c.stopImageStream();
      } catch (_) {}
      _streaming = false;
      try {
        await c?.dispose();
      } catch (_) {}
      try {
        await _detector.close();
      } catch (_) {}
    }();
    _releasing = done;
    await done;
  }
}
