#!/usr/bin/env bash
# Jalankan sekali dari folder face_sdk_example: ./setup.sh
set -e
flutter create . --platforms=android,ios --project-name face_sdk_example --org com.example
python3 tool/setup_platform.py
flutter pub get
echo "Taruh fas_model.tflite & mobilefacenet.tflite di assets/ lalu: flutter run"
