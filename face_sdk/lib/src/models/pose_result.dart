import 'dart:io';

class PoseResult {
  const PoseResult({required this.passed, required this.livenessScore, this.capturedImage});

  /// true bila semua gerakan selesai dan wajah terverifikasi asli.
  final bool passed;

  /// Skor liveness selama gerakan berlangsung.
  final double livenessScore;

  /// Foto wajah saat gerakan terakhir selesai.
  final File? capturedImage;
}
