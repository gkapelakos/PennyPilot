# Flutter
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.**

# TensorFlow Lite
-keep class org.tensorflow.lite.** { *; }
-keep class com.google.android.gms.tflite.** { *; }
-dontwarn org.tensorflow.lite.**
-dontwarn com.google.android.gms.tflite.**

# ML Kit
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Riverpod & Hive (if present)
-dontwarn riverpod**
-dontwarn hive**

# Isar
-keep class isar.** { *; }
-dontwarn isar.**

# Room constructs WorkManager's database by reflection before Flutter starts.
-keep class androidx.work.impl.WorkDatabase_Impl {
    <init>();
}

# Tesseract and Leptonica call Java methods by name through JNI.
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }
