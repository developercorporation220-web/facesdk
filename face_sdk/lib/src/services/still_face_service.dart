import 'dart:io';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;

import '../exceptions.dart';
import 'camera_image_utils.dart';

/// Deteksi + crop wajah dari file foto (untuk Face Matching).
class StillFaceService {
  final FaceDetector _detector = FaceDetector(options: FaceDetectorOptions());

  Future<img.Image> cropFace(File file) async {
    final decoded = img.decodeImage(await file.readAsBytes());
    if (decoded == null) {
      throw const FaceSdkException(FaceSdkError.noFaceDetected, 'Foto tidak dapat dibaca');
    }
    final image = img.bakeOrientation(decoded);
    final faces = await _detector.processImage(InputImage.fromFilePath(file.path));
    if (faces.isEmpty) {
      throw const FaceSdkException(FaceSdkError.noFaceDetected, 'Wajah tidak ditemukan pada foto');
    }
    // pakai wajah terbesar
    faces.sort((a, b) => (b.boundingBox.width * b.boundingBox.height)
        .compareTo(a.boundingBox.width * a.boundingBox.height));
    return CameraImageUtils.cropFace(image, faces.first.boundingBox, scale: 0.1);
  }

  Future<void> close() => _detector.close();
}
