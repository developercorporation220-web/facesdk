import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Hasil flash check.
class FlashOutcome {
  const FlashOutcome({required this.passed, required this.faceGain, required this.backgroundGain});

  final bool passed;

  /// Kenaikan kecerahan wajah saat layar putih, relatif terhadap saat layar gelap (0.10 = +10%).
  final double faceGain;

  /// Kenaikan kecerahan latar di sekitar wajah.
  final double backgroundGain;
}

/// Flash check: layar berkedip putih beberapa kali, lalu dibandingkan kecerahan wajah
/// saat layar putih vs gelap.
///
/// Wajah asli di dekat HP ikut terang saat layar putih, sedangkan latar yang jauh hampir tidak.
/// Gambar wajah di monitor memancarkan cahayanya sendiri dan berada di satu bidang datar,
/// sehingga wajah dan latarnya hampir tidak berubah (atau berubah sama besar).
class FlashChallenge {
  FlashChallenge({
    required this.minGain,
    required this.minContrast,
    required this.onFlashChanged,
    required this.onDone,
    this.setExposureLocked,
    this.phaseDuration = const Duration(milliseconds: 600),
    this.settle = const Duration(milliseconds: 220),
    this.debug = false,
  });

  /// Urutan fase: gelap, putih, gelap, putih, gelap.
  static const _pattern = [false, true, false, true, false];

  final double minGain, minContrast;
  final VoidCallback onFlashChanged;

  /// null bila data tidak cukup (mis. wajah hilang saat berkedip) dan perlu diulang.
  final void Function(FlashOutcome? outcome) onDone;
  final Future<void> Function(bool locked)? setExposureLocked;
  final Duration phaseDuration, settle;
  final bool debug;

  bool flashOn = false;
  int _phase = -1;
  bool _finished = false;
  Timer? _timer;
  final _starts = <DateTime>[];
  final _onFace = <double>[], _offFace = <double>[], _onBg = <double>[], _offBg = <double>[];

  bool get isRunning => _phase >= 0 && !_finished;
  bool get isDone => _finished;

  void start() {
    if (_phase >= 0) return;
    setExposureLocked?.call(true); // agar kamera tidak menyesuaikan kecerahan saat layar putih
    _next();
  }

  /// Ulangi dari awal (dipanggil bila data tidak cukup).
  void reset() {
    _timer?.cancel();
    _phase = -1;
    _finished = false;
    flashOn = false;
    _starts.clear();
    for (final l in [_onFace, _offFace, _onBg, _offBg]) {
      l.clear();
    }
    setExposureLocked?.call(false);
    onFlashChanged();
  }

  void _next() {
    _phase++;
    if (_phase >= _pattern.length) {
      _evaluate();
      return;
    }
    flashOn = _pattern[_phase];
    _starts.add(DateTime.now());
    onFlashChanged();
    _timer = Timer(phaseDuration, _next);
  }

  /// Masukkan kecerahan wajah & latar dari satu frame, berikut waktu frame itu diterima.
  void addSample(DateTime capturedAt, double faceLuma, double backgroundLuma) {
    if (!isRunning) return;
    // Cari fase saat frame diambil (bukan saat selesai dianalisis).
    var i = _starts.length - 1;
    while (i >= 0 && _starts[i].isAfter(capturedAt)) {
      i--;
    }
    if (i < 0 || capturedAt.isBefore(_starts[i].add(settle))) return; // layar/kamera belum stabil
    if (_pattern[i]) {
      _onFace.add(faceLuma);
      _onBg.add(backgroundLuma);
    } else {
      _offFace.add(faceLuma);
      _offBg.add(backgroundLuma);
    }
  }

  static double _mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;

  static double _gain(List<double> on, List<double> off) {
    if (on.isEmpty || off.isEmpty) return 0;
    final o = _mean(off);
    return (_mean(on) - o) / math.max(o, 10);
  }

  Future<void> _evaluate() async {
    _finished = true;
    flashOn = false;
    onFlashChanged();
    // Lepas kunci exposure dulu, baru umumkan hasil (layar bisa langsung menutup kamera).
    await setExposureLocked?.call(false);
    if (_onFace.length < 2 || _offFace.length < 2) {
      if (debug) debugPrint('[FaceSdk] flash: data kurang (on=${_onFace.length}, off=${_offFace.length}), diulang');
      onDone(null);
      return;
    }
    final faceGain = _gain(_onFace, _offFace);
    final bgGain = _gain(_onBg, _offBg);
    final passed = faceGain >= minGain && faceGain - bgGain >= minContrast;
    if (debug) {
      debugPrint('[FaceSdk] flash faceGain=${faceGain.toStringAsFixed(3)} bgGain=${bgGain.toStringAsFixed(3)} '
          '(min $minGain, kontras min $minContrast) -> ${passed ? 'REAL' : 'SPOOF'}');
    }
    onDone(FlashOutcome(passed: passed, faceGain: faceGain, backgroundGain: bgGain));
  }

  void dispose() => _timer?.cancel();
}
