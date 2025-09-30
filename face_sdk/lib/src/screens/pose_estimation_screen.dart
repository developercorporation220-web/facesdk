import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../config.dart';
import '../exceptions.dart';
import '../models/pose_result.dart';
import '../models/pose_step.dart';
import '../services/anti_spoof_service.dart';
import '../services/face_camera_session.dart';
import '../services/flash_challenge.dart';
import '../widgets/rolling_score.dart';
import '../widgets/flash_overlay.dart';
import '../widgets/scanner_frame.dart';
import '../widgets/sdk_theme.dart';
import 'scan_report_screen.dart';

class PoseEstimationScreen extends StatefulWidget {
  const PoseEstimationScreen({super.key, required this.config, required this.antiSpoof, required this.steps});

  final FaceSdkConfig config;
  final AntiSpoofService antiSpoof;
  final List<PoseStep> steps;

  @override
  State<PoseEstimationScreen> createState() => _PoseEstimationScreenState();
}

class _PoseEstimationScreenState extends State<PoseEstimationScreen> {
  static const _turnAngle = 18.0;

  late final FaceCameraSession _session = FaceCameraSession(
    minFaceRatio: widget.config.minFaceRatio,
    cropScale: widget.config.livenessCropScale,
  );
  late final RollingScore _window = RollingScore(widget.config.livenessWindowSize);
  Timer? _timeout;
  int _index = 0;
  bool _eyesWereOpen = false;
  bool _done = false;
  double _lastScore = 0;
  String? _notice;
  late final FlashChallenge _flash = FlashChallenge(
    minGain: widget.config.flashMinGain,
    minContrast: widget.config.flashMinContrast,
    debug: widget.config.debug,
    setExposureLocked: _session.lockExposure,
    onFlashChanged: () {
      if (mounted) setState(() {});
    },
    onDone: _onFlashDone,
  );
  late bool _flashPassed = !widget.config.flashCheck;
  int _flashRetries = 0;

  @override
  void initState() {
    super.initState();
    _timeout = Timer(widget.config.sessionTimeout, () => _finish(passed: false));
    _session.start(_onFrame).then((_) {
      if (mounted) setState(() {});
    }).catchError((Object e) {
      _setNotice(e is FaceSdkException && e.code == FaceSdkError.cameraDenied
          ? 'Izin kamera ditolak. Aktifkan di pengaturan aplikasi.'
          : 'Kamera gagal dibuka');
    });
  }

  final List<double> _scores = [];

  void _onFrame(FrameAnalysis a) {
    if (_done || !mounted) return;
    if (!a.hasSingleFace) return _setNotice('Wajah tidak ditemukan');
    if (a.faceCrop == null) return _setNotice('Dekatkan wajah ke kamera');

    // Tahap 1: flash check (layar berkedip putih) sebelum instruksi gerakan dimulai.
    if (!_flashPassed) {
      _flash.addSample(a.capturedAt, a.faceLuma!, a.backgroundLuma!);
      if (!_flash.isRunning && !_flash.isDone) _flash.start();
      return _setNotice('Tahan posisi wajah, layar akan berkedip');
    }

    // liveness tetap dihitung di setiap frame; keputusan akhir diambil setelah semua gerakan selesai
    final s = widget.antiSpoof.score(a.faceCrop!);
    _scores.add(s);
    _window.add(s);
    _lastScore = _window.average;

    if (_check(widget.steps[_index], a.face!)) {
      _index++;
      _eyesWereOpen = false;
      _notice = null;
      if (_index >= widget.steps.length) {
        final avg = _scores.reduce((x, y) => x + y) / _scores.length;
        _lastScore = avg;
        _finish(passed: avg >= widget.config.poseLivenessThreshold);
      } else {
        setState(() {});
      }
    } else {
      _setNotice(null);
    }
  }

  bool _check(PoseStep step, Face f) {
    switch (step) {
      case PoseStep.blink:
        final l = f.leftEyeOpenProbability, r = f.rightEyeOpenProbability;
        if (l == null || r == null) return false;
        if (l > 0.5 && r > 0.5) _eyesWereOpen = true;
        return _eyesWereOpen && l < 0.4 && r < 0.4;
      case PoseStep.smile:
        return (f.smilingProbability ?? 0) > 0.6;
      case PoseStep.turnRight:
        final y = f.headEulerAngleY ?? 0;
        return widget.config.invertTurnDirection ? y > _turnAngle : y < -_turnAngle;
      case PoseStep.turnLeft:
        final y = f.headEulerAngleY ?? 0;
        return widget.config.invertTurnDirection ? y < -_turnAngle : y > _turnAngle;
    }
  }

  void _onFlashDone(FlashOutcome? o) {
    if (_done || !mounted) return;
    if (o == null) {
      // wajah hilang/bergerak saat berkedip: ulangi, maksimal 3 kali
      if (++_flashRetries >= 3) {
        _finish(passed: false);
      } else {
        _flash.reset();
      }
      return;
    }
    if (!o.passed) {
      _finish(passed: false);
      return;
    }
    setState(() {
      _flashPassed = true;
      _notice = null;
    });
  }

  void _setNotice(String? n) {
    if (n != _notice && mounted) setState(() => _notice = n);
  }

  Future<void> _finish({required bool passed}) async {
    if (_done) return;
    _done = true;
    _timeout?.cancel();
    _flash.dispose();
    // Langkah terakhir selesai tepat saat gerakan (mata terpejam/menoleh), jadi tunggu sebentar
    // agar foto untuk face matching berisi wajah normal menghadap kamera.
    if (passed) await Future<void>.delayed(const Duration(milliseconds: 800));
    final photo = passed && mounted ? await _session.capture() : null;
    // Lepas kamera sekarang, jangan tunggu dispose(). dispose() baru jalan setelah animasi pop selesai,
    // padahal layar berikutnya (pose di alur gabungan) langsung membuka kamera yang sama.
    await _session.dispose();
    if (mounted) setState(() {});
    final result = PoseResult(passed: passed, livenessScore: _lastScore, capturedImage: photo);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScanReportScreen(title: 'Pose Estimation', isReal: passed, score: _lastScore),
      ),
    );
    if (mounted) Navigator.pop(context, result);
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _flash.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stepIndex = _index < widget.steps.length ? _index : widget.steps.length - 1;
    final current = widget.steps[stepIndex];
    return Theme(
      data: sdkDarkTheme(context),
      child: Stack(
        children: [
          Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(title: const Text('Pose Estimation')),
            body: PoseFrame(
              controller: _session.controller,
              instruction: _notice ?? current.instruction,
              step: stepIndex,
              total: widget.steps.length,
              warning: _notice != null,
            ),
          ),
          FlashOverlay(on: _flash.flashOn && !_done),
        ],
      ),
    );
  }
}
