import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../config.dart';
import '../exceptions.dart';
import '../models/liveness_result.dart';
import '../services/anti_spoof_service.dart';
import '../services/face_camera_session.dart';
import '../services/flash_challenge.dart';
import '../widgets/rolling_score.dart';
import '../widgets/flash_overlay.dart';
import '../widgets/scanner_frame.dart';
import '../widgets/sdk_theme.dart';
import 'scan_report_screen.dart';

class LivenessScannerScreen extends StatefulWidget {
  const LivenessScannerScreen({super.key, required this.config, required this.antiSpoof});

  final FaceSdkConfig config;
  final AntiSpoofService antiSpoof;

  @override
  State<LivenessScannerScreen> createState() => _LivenessScannerScreenState();
}

class _LivenessScannerScreenState extends State<LivenessScannerScreen> {
  late final FaceCameraSession _session = FaceCameraSession(
    minFaceRatio: widget.config.minFaceRatio,
    cropScale: widget.config.livenessCropScale,
  );
  late final RollingScore _window = RollingScore(widget.config.livenessWindowSize);
  Timer? _timeout;
  String _message = 'Wajah tidak ditemukan';
  bool _done = false;
  int _frames = 0;
  double _lastScore = 0;
  Uint8List? _debugPng;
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
    _timeout = Timer(widget.config.sessionTimeout, () => _finish(isReal: false));
    _start();
  }

  Future<void> _start() async {
    try {
      await _session.start(_onFrame);
      if (mounted) setState(() {});
    } on FaceSdkException catch (e) {
      _setMessage(e.code == FaceSdkError.cameraDenied
          ? 'Izin kamera ditolak. Aktifkan di pengaturan aplikasi.'
          : 'Kamera gagal dibuka');
    } catch (_) {
      _setMessage('Kamera gagal dibuka');
    }
  }

  void _onFrame(FrameAnalysis a) {
    if (_done || !mounted) return;
    if (a.faceCount == 0) return _setMessage('Wajah tidak ditemukan');
    if (a.faceCount > 1) return _setMessage('Pastikan hanya satu wajah di depan kamera');
    if (a.faceCrop == null) return _setMessage('Dekatkan wajah ke kamera');

    // Tahap 1: flash check (layar berkedip putih) sebelum model liveness dinilai.
    if (!_flashPassed) {
      _flash.addSample(a.capturedAt, a.faceLuma!, a.backgroundLuma!);
      if (!_flash.isRunning && !_flash.isDone) _flash.start();
      return _setMessage('Tahan posisi wajah, layar akan berkedip');
    }

    final raw = widget.antiSpoof.score(a.faceCrop!);
    if (widget.config.debug) {
      _debugPng = Uint8List.fromList(img.encodePng(img.copyResize(a.faceCrop!, width: 112)));
    }
    _window.add(raw);
    _frames++;
    _lastScore = _window.average;
    _setMessage('Menganalisis... ${(_lastScore * 100).toStringAsFixed(0)}%');
    if (widget.config.debug && mounted) setState(() {});

    if (_window.isFull && _lastScore >= widget.config.livenessThreshold) {
      _finish(isReal: true);
    } else if (_frames >= widget.config.livenessMaxFrames) {
      _finish(isReal: false);
    }
  }

  void _onFlashDone(FlashOutcome? o) {
    if (_done || !mounted) return;
    if (o == null) {
      // wajah hilang/bergerak saat berkedip: ulangi, maksimal 3 kali
      if (++_flashRetries >= 3) {
        _finish(isReal: false);
      } else {
        _flash.reset();
      }
      return;
    }
    if (!o.passed) {
      _finish(isReal: false);
      return;
    }
    setState(() => _flashPassed = true);
  }

  void _setMessage(String m) {
    if (m != _message && mounted) setState(() => _message = m);
  }

  Future<void> _finish({required bool isReal}) async {
    if (_done) return;
    _done = true;
    _timeout?.cancel();
    _flash.dispose();
    final photo = isReal ? await _session.capture() : null;
    // Lepas kamera sekarang, jangan tunggu dispose(). dispose() baru jalan setelah animasi pop selesai,
    // padahal layar berikutnya (pose di alur gabungan) langsung membuka kamera yang sama.
    await _session.dispose();
    if (mounted) setState(() {});
    final result = LivenessResult(isReal: isReal, score: _lastScore, capturedImage: photo);
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ScanReportScreen(isReal: isReal, score: _lastScore),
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
    return Theme(
      data: sdkDarkTheme(context),
      child: Stack(
        children: [
          Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(title: const Text('Liveness Scanner')),
            body: Padding(
              padding: const EdgeInsets.only(top: kToolbarHeight),
              child: Stack(
                children: [
                  LivenessFrame(controller: _session.controller, message: _message),
                  if (_debugPng != null)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        decoration: BoxDecoration(border: Border.all(color: Colors.yellow)),
                        child: Image.memory(_debugPng!, width: 84, gaplessPlayback: true),
                      ),
                    ),
                ],
              ),
            ),
          ),
          FlashOverlay(on: _flash.flashOn && !_done),
        ],
      ),
    );
  }
}
