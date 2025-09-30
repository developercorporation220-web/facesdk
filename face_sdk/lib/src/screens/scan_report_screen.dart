import 'package:flutter/material.dart';

import '../widgets/sdk_theme.dart';

/// Layar Scan Report: Verified Real / Spoof Detected + AI Confidence Score.
class ScanReportScreen extends StatelessWidget {
  const ScanReportScreen({
    super.key,
    required this.isReal,
    required this.score,
    this.title = 'Scan Report',
    this.closeLabel = 'Kembali ke Dashboard',
  });

  final bool isReal;
  final double score;
  final String title;
  final String closeLabel;

  @override
  Widget build(BuildContext context) {
    final color = isReal ? SdkColors.green : SdkColors.red;
    return Theme(
      data: sdkDarkTheme(context),
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          title: Text(title),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Icon(isReal ? Icons.check_circle_outline : Icons.warning_amber_rounded, color: color, size: 110),
                const SizedBox(height: 28),
                Text(
                  isReal ? 'Verified Real' : 'Spoof Detected',
                  style: TextStyle(color: color, fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 28),
                Container(
                  width: 240,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.10),
                    border: Border.all(color: color.withValues(alpha: 0.5)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      const Text('AI Confidence Score', style: TextStyle(color: SdkColors.textMuted, fontSize: 15)),
                      const SizedBox(height: 8),
                      Text(
                        '${(score * 100).toStringAsFixed(1)}%',
                        style: TextStyle(color: color, fontSize: 46, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 3),
                FilledButton(onPressed: () => Navigator.pop(context), child: Text(closeLabel)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
