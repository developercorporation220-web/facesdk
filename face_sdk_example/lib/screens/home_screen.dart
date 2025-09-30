import 'dart:io';

import 'package:face_sdk/face_sdk.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _log = 'Belum ada hasil';
  bool _activated = FaceSdk.instance.isActivated;
  bool _wrongSerial = false;

  @override
  void initState() {
    super.initState();
    // Wajib di HP: serial number diminta sekali saja; bila sudah pernah benar, langsung lolos.
    if (!_activated) WidgetsBinding.instance.addPostFrameCallback((_) => _aktivasi());
  }

  Future<void> _aktivasi() async {
    final ok = await FaceSdk.instance.ensureActivated(context);
    if (mounted) setState(() {
      _activated = ok;
      _wrongSerial = !ok;
    });
  }

  void _setLog(String s) => setState(() => _log = s);

  Future<void> cekLiveness() async {
    final LivenessResult? hasil = await FaceSdk.instance.startLiveness(context);
    if (hasil == null) return; // pengguna menutup layar
    _setLog(hasil.isReal
        ? 'Verified Real, skor: ${hasil.score}'
        : 'Spoof Detected, skor: ${hasil.score}');
  }

  Future<void> cekPose() async {
    final PoseResult? hasil = await FaceSdk.instance.startPoseEstimation(
      context,
      steps: [PoseStep.blink, PoseStep.smile, PoseStep.turnRight, PoseStep.turnLeft],
    );
    if (hasil == null) return;
    _setLog(hasil.passed ? 'Pose lolos, skor liveness: ${hasil.livenessScore}' : 'Spoof Detected');
  }

  Future<void> cekMatching() async {
    final r = await FaceSdk.instance.startFaceMatching(context);
    if (r == null) return;
    _setLog('Kemiripan ${(r.similarity * 100).toStringAsFixed(1)}% - ${r.isMatch ? 'Cocok' : 'Tidak Cocok'}');
  }

  Future<void> alurGabungan() async {
    final ref = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (ref == null || !mounted) return;
    try {
      final hasil = await verifikasiWajah(context, File(ref.path));
      _setLog(hasil);
    } on FaceSdkException catch (e) {
      _setLog('Verifikasi wajah GAGAL: ${e.message ?? e.code.name}');
    }
  }

  /// Bab 8: liveness -> pose -> face matching. Mengembalikan keterangan hasil tiap langkah.
  Future<String> verifikasiWajah(BuildContext context, File fotoReferensi) async {
    final liveness = await FaceSdk.instance.startLiveness(context);
    if (liveness == null) return 'Verifikasi dibatalkan';
    if (!liveness.isReal) return 'Verifikasi wajah GAGAL di liveness (skor ${_pct(liveness.score)})';
    if (!context.mounted) return 'Verifikasi dibatalkan';

    final pose = await FaceSdk.instance.startPoseEstimation(context, steps: [PoseStep.blink]);
    if (pose == null) return 'Verifikasi dibatalkan';
    if (!pose.passed) return 'Verifikasi wajah GAGAL di pose estimation (skor ${_pct(pose.livenessScore)})';
    final foto = pose.capturedImage ?? liveness.capturedImage;
    if (foto == null) return 'Verifikasi wajah GAGAL: foto wajah tidak berhasil diambil';

    final match = await FaceSdk.instance.matchFaces(fotoReferensi, foto);
    final ambang = _pct(FaceSdk.instance.config.matchThreshold);
    return match.isMatch
        ? 'Verifikasi wajah BERHASIL (kemiripan ${_pct(match.similarity)}, ambang $ambang)'
        : 'Verifikasi wajah GAGAL di face matching (kemiripan ${_pct(match.similarity)}, ambang $ambang)';
  }

  String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';

  @override
  Widget build(BuildContext context) {
    if (!_activated) {
      // Aplikasi tidak bisa dipakai sebelum serial number benar.
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 64, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  _wrongSerial ? 'Serial number anda salah' : 'Aplikasi belum diaktivasi',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red),
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _aktivasi, child: const Text('Masukkan Serial Number')),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Face SDK Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(onPressed: cekLiveness, icon: const Icon(Icons.face), label: const Text('Liveness Detection')),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: cekPose, icon: const Icon(Icons.accessibility_new), label: const Text('Pose Estimation')),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: cekMatching, icon: const Icon(Icons.compare), label: const Text('Face Matching 1:1')),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: alurGabungan, icon: const Icon(Icons.verified_user), label: const Text('Alur Gabungan')),
            const SizedBox(height: 24),
            Text(_log, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
