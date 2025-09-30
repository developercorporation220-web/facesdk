import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../config.dart';
import '../exceptions.dart';

/// Model anti-spoofing (fas_model.tflite). Mengembalikan skor "asli" 0.0 - 1.0.
class AntiSpoofService {
  AntiSpoofService._(this._interpreter, this._config) {
    final inT = _interpreter.getInputTensor(0);
    final outT = _interpreter.getOutputTensor(0);
    final shape = inT.shape; // [1,H,W,3] atau [1,3,H,W]
    _nchw = shape.length == 4 && shape[1] == 3;
    _h = _nchw ? shape[2] : shape[1];
    _w = _nchw ? shape[3] : shape[2];
    _outLen = outT.shape.fold<int>(1, (a, b) => a * b);
    final inType = inT.type.toString().toLowerCase();
    _inInt = inType.contains('int8');
    _inSigned = _inInt && !inType.contains('uint8');
    final outType = outT.type.toString().toLowerCase();
    _outInt = outType.contains('int');
    try {
      _outScale = outT.params.scale;
      _outZero = outT.params.zeroPoint;
    } catch (_) {}
    if (_config.debug) {
      debugPrint('[FaceSdk] liveness input=${inT.shape} $inType | output=${outT.shape} $outType');
    }
  }

  final Interpreter _interpreter;
  final FaceSdkConfig _config;
  late final bool _nchw, _inInt, _inSigned, _outInt;
  late final int _h, _w, _outLen;
  double _outScale = 0;
  int _outZero = 0;

  static Future<AntiSpoofService> load(FaceSdkConfig config) async {
    try {
      final interpreter = await Interpreter.fromAsset(config.livenessModelAsset);
      return AntiSpoofService._(interpreter, config);
    } catch (e) {
      throw FaceSdkException(FaceSdkError.modelLoadFailed,
          'Model liveness tidak ditemukan (${config.livenessModelAsset}): $e');
    }
  }

  double _norm(num v) {
    switch (_config.livenessNormalization) {
      case LivenessNormalization.zeroToOne:
        return v / 255.0;
      case LivenessNormalization.minusOneToOne:
        return (v - 127.5) / 127.5;
      case LivenessNormalization.raw255:
        return v.toDouble();
    }
  }

  double score(img.Image face) {
    final resized = img.copyResize(face, width: _w, height: _h);
    final n = _h * _w * 3;

    // Pakai if/else agar setiap assignment dicek terpisah terhadap List<num>
    // (operator ?: membuat tipe statisnya jadi TypedData).
    final List<num> data;
    if (!_inInt) {
      data = Float32List(n);
    } else if (_inSigned) {
      data = Int8List(n);
    } else {
      data = Uint8List(n);
    }

    // Untuk input int, pastikan nilainya int (Int8List/Uint8List menolak double).
    num conv(num v) => _inInt ? (_inSigned ? v.toInt() - 128 : v.toInt()) : _norm(v);
    num ch(img.Pixel p, int c) {
      final i = _config.livenessBgr ? 2 - c : c;
      return i == 0 ? p.r : i == 1 ? p.g : p.b;
    }

    var i = 0;
    if (_nchw) {
      for (var c = 0; c < 3; c++) {
        for (var y = 0; y < _h; y++) {
          for (var x = 0; x < _w; x++) {
            data[i++] = conv(ch(resized.getPixel(x, y), c));
          }
        }
      }
    } else {
      for (var y = 0; y < _h; y++) {
        for (var x = 0; x < _w; x++) {
          final p = resized.getPixel(x, y);
          for (var c = 0; c < 3; c++) {
            data[i++] = conv(ch(p, c));
          }
        }
      }
    }

    final shape = _nchw ? [1, 3, _h, _w] : [1, _h, _w, 3];
    final output = (_outInt ? List.filled(_outLen, 0) : List.filled(_outLen, 0.0)).reshape([1, _outLen]);
    _interpreter.run((data as List).reshape(shape), output);
    final raw = (output[0] as List).map((e) => (e as num).toDouble()).toList();
    final out = _outInt
        ? raw.map((e) => _outScale == 0 ? e / 255.0 : (e - _outZero) * _outScale).toList()
        : raw;
    final s = _interpret(out);
    if (_config.debug) {
      debugPrint('[FaceSdk] liveness raw=${out.map((e) => e.toStringAsFixed(3)).toList()} -> real=${s.toStringAsFixed(3)}');
    }
    return s;
  }

  double _interpret(List<double> out) {
    if (out.length == 1) {
      final v = out.first;
      return (v >= 0 && v <= 1) ? v : 1 / (1 + math.exp(-v));
    }
    final maxV = out.reduce(math.max);
    final exps = out.map((e) => math.exp(e - maxV)).toList();
    final sum = exps.reduce((a, b) => a + b);
    final idx = _config.livenessRealClassIndex.clamp(0, out.length - 1);
    return exps[idx] / sum;
  }

  void close() => _interpreter.close();
}
