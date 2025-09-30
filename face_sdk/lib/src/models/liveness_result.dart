import 'dart:io';

class LivenessResult {
  const LivenessResult({required this.isReal, required this.score, this.capturedImage});

  /// true bila wajah dinyatakan asli.
  final bool isReal;

  /// Skor keyakinan AI, 0.0 - 1.0.
  final double score;

  /// Foto wajah saat verifikasi berhasil.
  final File? capturedImage;
}
