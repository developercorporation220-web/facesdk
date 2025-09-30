import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

/// Konversi [CameraImage] (NV21 di Android, BGRA8888 di iOS) ke format yang dipakai ML Kit dan model.
class CameraImageUtils {
  static InputImageRotation rotationFor(int sensorOrientation) =>
      InputImageRotationValue.fromRawValue(sensorOrientation) ?? InputImageRotation.rotation0deg;

  static InputImage? toInputImage(CameraImage image, int sensorOrientation) {
    final format = Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888;
    if (image.planes.isEmpty) return null;
    final plane = image.planes.first;
    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotationFor(sensorOrientation),
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  /// Konversi ke RGB lalu diputar agar tegak (sesuai koordinat bounding box ML Kit).
  static img.Image toUprightRgb(CameraImage image, int sensorOrientation) {
    final rgb = Platform.isAndroid ? _nv21ToRgb(image) : _bgraToRgb(image);
    return sensorOrientation == 0 ? rgb : img.copyRotate(rgb, angle: sensorOrientation);
  }

  static img.Image _bgraToRgb(CameraImage image) {
    final plane = image.planes.first;
    return img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: plane.bytes.buffer,
      rowStride: plane.bytesPerRow,
      order: img.ChannelOrder.bgra,
      numChannels: 4,
    );
  }

  static img.Image _nv21ToRgb(CameraImage image) {
    final w = image.width, h = image.height;
    final Uint8List data = image.planes.first.bytes;
    final out = img.Image(width: w, height: h);
    final frameSize = w * h;
    for (var y = 0; y < h; y++) {
      final uvRow = frameSize + (y >> 1) * w;
      for (var x = 0; x < w; x++) {
        final yy = data[y * w + x];
        final uvIndex = uvRow + (x & ~1);
        final v = data[uvIndex] - 128;
        final u = data[uvIndex + 1] - 128;
        final r = (yy + 1.402 * v).round().clamp(0, 255);
        final g = (yy - 0.344136 * u - 0.714136 * v).round().clamp(0, 255);
        final b = (yy + 1.772 * u).round().clamp(0, 255);
        out.setPixelRgb(x, y, r, g, b);
      }
    }
    return out;
  }

  /// Potong wajah dengan margin [scale] (mis. 0.2 = 20%).
  static img.Image cropFace(img.Image src, Rect box, {double scale = 0.2}) {
    final mx = box.width * scale, my = box.height * scale;
    final x = (box.left - mx).clamp(0, src.width - 1).toInt();
    final y = (box.top - my).clamp(0, src.height - 1).toInt();
    final w = (box.width + 2 * mx).clamp(1, src.width - x).toInt();
    final h = (box.height + 2 * my).clamp(1, src.height - y).toInt();
    return img.copyCrop(src, x: x, y: y, width: w, height: h);
  }

  /// Crop wajah untuk model liveness, mengikuti cara MiniFASNet dilatih (CropImage Minivision):
  /// kotak diperbesar [scale] kali dari pusat wajah, skala dikecilkan bila melebihi frame,
  /// dan kotak digeser (bukan dipotong) agar tetap di dalam gambar.
  static img.Image cropForLiveness(img.Image src, Rect box, {double scale = 4.0}) {
    final srcW = src.width.toDouble(), srcH = src.height.toDouble();
    final boxW = box.width, boxH = box.height;
    final s = [scale, (srcH - 1) / boxH, (srcW - 1) / boxW].reduce((a, b) => a < b ? a : b);
    final newW = boxW * s, newH = boxH * s;
    final cx = box.left + boxW / 2, cy = box.top + boxH / 2;

    var x1 = cx - newW / 2, y1 = cy - newH / 2;
    var x2 = cx + newW / 2, y2 = cy + newH / 2;
    if (x1 < 0) {
      x2 -= x1;
      x1 = 0;
    }
    if (y1 < 0) {
      y2 -= y1;
      y1 = 0;
    }
    if (x2 > srcW - 1) {
      x1 -= x2 - srcW + 1;
      x2 = srcW - 1;
    }
    if (y2 > srcH - 1) {
      y1 -= y2 - srcH + 1;
      y2 = srcH - 1;
    }
    final l = x1.toInt().clamp(0, src.width - 1), t = y1.toInt().clamp(0, src.height - 1);
    final r = x2.toInt().clamp(l, src.width - 1), b = y2.toInt().clamp(t, src.height - 1);
    return img.copyCrop(src, x: l, y: t, width: r - l + 1, height: b - t + 1);
  }

  /// Rata-rata kecerahan (luma 0..255) bagian tengah wajah dan latar di luar wajah.
  /// Dipakai flash check. Piksel diambil berselang agar cepat.
  static (double face, double background) faceAndBackgroundLuma(img.Image src, Rect box, {int step = 4}) {
    final fx1 = box.left + box.width * 0.25, fx2 = box.right - box.width * 0.25;
    final fy1 = box.top + box.height * 0.2, fy2 = box.bottom - box.height * 0.2;
    final cx = box.center.dx, cy = box.center.dy;
    final bx1 = cx - box.width * 0.9, bx2 = cx + box.width * 0.9; // latar: di luar 1,8x kotak wajah
    final by1 = cy - box.height * 0.9, by2 = cy + box.height * 0.9;
    var faceSum = 0.0, bgSum = 0.0;
    var faceN = 0, bgN = 0;
    for (var y = 0; y < src.height; y += step) {
      for (var x = 0; x < src.width; x += step) {
        final inFace = x >= fx1 && x <= fx2 && y >= fy1 && y <= fy2;
        final inBg = x < bx1 || x > bx2 || y < by1 || y > by2;
        if (!inFace && !inBg) continue;
        final p = src.getPixel(x, y);
        final l = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        if (inFace) {
          faceSum += l;
          faceN++;
        } else {
          bgSum += l;
          bgN++;
        }
      }
    }
    final face = faceN == 0 ? 0.0 : faceSum / faceN;
    return (face, bgN == 0 ? face : bgSum / bgN);
  }
}
