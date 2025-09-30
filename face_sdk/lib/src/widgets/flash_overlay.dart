import 'package:flutter/material.dart';

/// Layar putih penuh untuk flash check. Tidak menghalangi sentuhan.
class FlashOverlay extends StatelessWidget {
  const FlashOverlay({super.key, required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: on ? 1 : 0,
          duration: const Duration(milliseconds: 60),
          child: const ColoredBox(color: Colors.white),
        ),
      ),
    );
  }
}
