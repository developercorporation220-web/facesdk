import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Warna & tema gelap Face SDK (mengikuti tampilan manual book).
class SdkColors {
  static const background = Color(0xFF121217);
  static const surface = Color(0xFF1A1A20);
  static const blue = Color(0xFF3F8CFF);
  static const green = Color(0xFF4CAF50);
  static const red = Color(0xFFFF5252);
  static const textMuted = Color(0xFFB0B0B8);
}

/// Tema gelap penuh milik SDK. Tidak bergantung pada tema aplikasi host,
/// sehingga teks selalu terbaca meskipun aplikasi memakai tema terang.
ThemeData sdkDarkTheme(BuildContext context) {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: SdkColors.background,
    colorScheme: base.colorScheme.copyWith(
      primary: SdkColors.blue,
      onPrimary: Colors.white,
      surface: SdkColors.surface,
      onSurface: Colors.white,
      error: SdkColors.red,
    ),
    textTheme: base.textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
    iconTheme: const IconThemeData(color: Colors.white),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      foregroundColor: Colors.white,
      iconTheme: IconThemeData(color: Colors.white),
      titleTextStyle: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w500),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      hintStyle: TextStyle(color: SdkColors.textMuted),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Colors.white),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: SdkColors.blue,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.white12,
        disabledForegroundColor: Colors.white38,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ),
  );
}

/// Preview kamera yang memenuhi area (cover), tanpa distorsi.
class CoverCameraPreview extends StatelessWidget {
  const CoverCameraPreview({super.key, required this.controller});

  final CameraController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null || !c.value.isInitialized || c.value.previewSize == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final size = c.value.previewSize!; // landscape: width > height
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: size.height, height: size.width, child: CameraPreview(c)),
      ),
    );
  }
}
