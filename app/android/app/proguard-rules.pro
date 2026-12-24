# Keep Room / WorkManager generated implementations (used by google_mobile_ads)
-keep class * extends androidx.room.RoomDatabase { *; }
-keep class androidx.work.** { *; }
-keep class * extends androidx.work.ListenableWorker { *; }

# Ignore unused optional ML Kit text recognition scripts referenced by google_mlkit_text_recognition
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Keep Offline AI JNI & ONNX Runtime classes
-keep class org.eimg.mboard.translation.Decoder { *; }
-keep class ai.onnxruntime.** { *; }
-dontwarn ai.onnxruntime.**
