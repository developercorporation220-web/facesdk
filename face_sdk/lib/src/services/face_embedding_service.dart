import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../config.dart';
import '../exceptions.dart';

/// Model MobileFaceNet (mobilefacenet.tflite): wajah -> embedding, lalu cosine similarity.
class FaceEmbeddingService {
  FaceEmbeddingService._(this._interpreter) {
    final shape = _interpreter.getInputTensor(0).shape; // [1,112,112,3]
    _h = shape[1];
    _w = shape[2];
    _dim = _interpreter.getOutputTensor(0).shape.last;
  }

  final Interpreter _interpreter;
  late final int _h, _w, _dim;

  static Future<FaceEmbeddingService> load(FaceSdkConfig config) async {
    try {
      return FaceEmbeddingService._(await Interpreter.fromAsset(config.matchModelAsset));
    } catch (e) {
      throw FaceSdkException(FaceSdkError.modelLoadFailed,
          'Model face matching tidak ditemukan (${config.matchModelAsset}): $e');
    }
  }

  List<double> embed(img.Image face) {
    final resized = img.copyResize(face, width: _w, height: _h);
    final input = Float32List(_h * _w * 3);
    var i = 0;
    for (var y = 0; y < _h; y++) {
      for (var x = 0; x < _w; x++) {
        final p = resized.getPixel(x, y);
        input[i++] = (p.r - 127.5) / 128.0;
        input[i++] = (p.g - 127.5) / 128.0;
        input[i++] = (p.b - 127.5) / 128.0;
      }
    }
    final output = List.filled(_dim, 0.0).reshape([1, _dim]);
    _interpreter.run(input.reshape([1, _h, _w, 3]), output);
    final v = (output[0] as List).map((e) => (e as num).toDouble()).toList();
    final norm = math.sqrt(v.fold<double>(0, (a, b) => a + b * b));
    return norm == 0 ? v : v.map((e) => e / norm).toList();
  }

  /// Skor kemiripan 0.0 - 1.0 dari dua embedding yang sudah dinormalisasi L2.
  ///
  /// Memakai skala yang sama dengan demo asli MobileFaceNet (sirius-ai/MobileFaceNet_TF):
  /// skor = 1 - jarak²/4 = (1 + cosine) / 2. Pada skala ini ambang 0.80 setara cosine 0.60,
  /// ambang yang dipakai model ini aslinya. Cosine mentah 0.80 terlalu ketat: foto berbeda
  /// dari orang yang sama umumnya hanya mencapai cosine 0.5 - 0.75.
  static double similarity(List<double> a, List<double> b) {
    var dot = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
    }
    return ((1 + dot) / 2).clamp(0.0, 1.0);
  }

  void close() => _interpreter.close();
}
