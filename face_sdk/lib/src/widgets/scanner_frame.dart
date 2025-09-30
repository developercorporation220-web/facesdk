import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import 'sdk_theme.dart';

/// Tampilan Liveness Scanner: bingkai potret dengan sudut putih, garis scan hijau,
/// dan pil status di bawah (sesuai manual book).
class LivenessFrame extends StatefulWidget {
  const LivenessFrame({super.key, required this.controller, required this.message});

  final CameraController? controller;
  final String message;

  @override
  State<LivenessFrame> createState() => _LivenessFrameState();
}

class _LivenessFrameState extends State<LivenessFrame> with SingleTickerProviderStateMixin {
  late final AnimationController _scan =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat(reverse: true);

  @override
  void dispose() {
    _scan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2A0D10), Color(0xFF0B0B0D)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.78,
                  child: AspectRatio(
                    aspectRatio: 0.8,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: ColoredBox(
                            color: Colors.black,
                            child: CoverCameraPreview(controller: widget.controller),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _scan,
                          builder: (_, __) => Align(
                            alignment: Alignment(0, _scan.value * 2 - 1),
                            child: Container(height: 2, color: SdkColors.green),
                          ),
                        ),
                        const CustomPaint(painter: _CornerPainter()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(32, 0, 32, 28),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                border: Border.all(color: Colors.white54),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                widget.message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  const _CornerPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const len = 26.0, r = 12.0;
    final w = size.width, h = size.height;
    Path corner(double x, double y, double dx, double dy) => Path()
      ..moveTo(x + dx * len, y)
      ..lineTo(x + dx * r, y)
      ..quadraticBezierTo(x, y, x, y + dy * r)
      ..lineTo(x, y + dy * len);
    canvas.drawPath(corner(0, 0, 1, 1), p);
    canvas.drawPath(corner(w, 0, -1, 1), p);
    canvas.drawPath(corner(0, h, 1, -1), p);
    canvas.drawPath(corner(w, h, -1, -1), p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Tampilan Pose Estimation: kamera layar penuh, indikator langkah, dan kartu instruksi biru.
class PoseFrame extends StatelessWidget {
  const PoseFrame({
    super.key,
    required this.controller,
    required this.instruction,
    required this.step,
    required this.total,
    this.warning = false,
  });

  final CameraController? controller;
  final String instruction;
  final int step, total;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final color = warning ? SdkColors.red : SdkColors.blue;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: Colors.grey.shade700, child: CoverCameraPreview(controller: controller)),
        const CustomPaint(painter: _OvalMaskPainter()),
        SafeArea(
          child: Column(
            children: [
              const SizedBox(height: kToolbarHeight + 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 100),
                child: Row(
                  children: [
                    for (var i = 0; i < total; i++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= step ? SdkColors.blue : Colors.white54,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                margin: const EdgeInsets.fromLTRB(28, 0, 28, 32),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  border: Border.all(color: color, width: 2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      instruction,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(strokeWidth: 3, color: color.withValues(alpha: 0.7)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Meredupkan area di luar oval wajah dan memberi garis tipis.
class _OvalMaskPainter extends CustomPainter {
  const _OvalMaskPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.40),
      width: size.width * 0.78,
      height: size.width * 0.78 * 1.35,
    );
    final path = Path()
      ..addRect(Offset.zero & size)
      ..addOval(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: 0.25));
    canvas.drawOval(rect, Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
