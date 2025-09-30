import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../exceptions.dart';
import '../face_sdk.dart';
import '../models/face_match_result.dart';
import '../widgets/sdk_theme.dart';

class FaceMatchingScreen extends StatefulWidget {
  const FaceMatchingScreen({super.key, required this.sdk, this.imageA, this.imageB});

  final FaceSdk sdk;
  final File? imageA;
  final File? imageB;

  @override
  State<FaceMatchingScreen> createState() => _FaceMatchingScreenState();
}

class _FaceMatchingScreenState extends State<FaceMatchingScreen> {
  final _picker = ImagePicker();
  File? _a, _b;
  FaceMatchResult? _result;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _a = widget.imageA;
    _b = widget.imageB;
    if (_a != null && _b != null) WidgetsBinding.instance.addPostFrameCallback((_) => _compare());
  }

  Future<void> _pick(bool isA) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: SdkColors.surface,
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.photo_library, color: Colors.white),
            title: const Text('Galeri', style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera, color: Colors.white),
            title: const Text('Kamera', style: TextStyle(color: Colors.white)),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
        ]),
      ),
    );
    if (source == null) return;
    final x = await _picker.pickImage(source: source, maxWidth: 1280);
    if (x == null) return;
    setState(() {
      isA ? _a = File(x.path) : _b = File(x.path);
      _result = null;
      _error = null;
    });
  }

  Future<void> _compare() async {
    if (_a == null || _b == null) return;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final r = await widget.sdk.matchFaces(_a!, _b!);
      if (mounted) setState(() => _result = r);
    } on FaceSdkException catch (e) {
      if (mounted) {
        setState(() => _error =
            e.code == FaceSdkError.noFaceDetected ? 'Wajah tidak ditemukan pada salah satu foto' : e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _slot(File? file, bool isA) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _pick(isA),
        child: AspectRatio(
          aspectRatio: 0.78,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24, width: 2),
            ),
            clipBehavior: Clip.antiAlias,
            child: file == null
                ? const Center(child: Icon(Icons.add_a_photo_outlined, color: Colors.black45, size: 36))
                : Image.file(file, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _result;
    final ok = r?.isMatch ?? false;
    final color = ok ? SdkColors.green : SdkColors.red;
    return Theme(
      data: sdkDarkTheme(context),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.pop(context, r)),
          title: const Text('Face Matching 1:1'),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              children: [
                const Text(
                  'Bandingkan dua wajah untuk memverifikasi\nkecocokan identitas (1:1 Verification).',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: SdkColors.textMuted, fontSize: 15),
                ),
                const SizedBox(height: 20),
                Row(children: [_slot(_a, true), const SizedBox(width: 14), _slot(_b, false)]),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: (_a != null && _b != null && !_loading) ? _compare : null,
                  icon: _loading
                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.compare),
                  label: const Text('VERIFIKASI KECOCOKAN'),
                ),
                const SizedBox(height: 20),
                if (_error != null)
                  Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: SdkColors.red)),
                if (r != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 22),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.10),
                      border: Border.all(color: color, width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          ok ? 'COCOK! (Identik)' : 'TIDAK COCOK',
                          style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Kemiripan: ${(r.similarity * 100).toStringAsFixed(1)}%',
                          style: TextStyle(color: color, fontSize: 30, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
