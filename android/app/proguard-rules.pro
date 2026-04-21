# Flutter wrapper
-keep class io.flutter.** { *; }
-keep class io.flutter.plugin.** { *; }
-dontwarn io.flutter.embedding.**

# Hive
-keep class hive.** { *; }
-keepclassmembers class * extends hive.HiveObject { *; }

# Mobile scanner / MLKit
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.vision.** { *; }
-dontwarn com.google.mlkit.**

# WakeScan native
-keep class com.wakescan.pro.** { *; }
