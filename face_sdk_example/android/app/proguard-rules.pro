# tflite_flutter: GPU delegate opsional, kelasnya memang tidak ikut terpasang
-dontwarn org.tensorflow.lite.gpu.GpuDelegateFactory$Options
-dontwarn org.tensorflow.lite.gpu.**
-keep class org.tensorflow.lite.** { *; }