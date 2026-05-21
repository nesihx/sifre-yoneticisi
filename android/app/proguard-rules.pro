# Flutter security and crypto libraries
-keep class com.google.** { *; }
-keep class com.lambdaworks.** { *; }
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**

# Hive database
-keep class com.hive.** { *; }
-dontwarn com.hive.**

# Keep Flutter and Dart
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**

# Local auth
-keep class androidx.biometric.** { *; }

# Keep javax.lang.model for error-prone annotations
-keep class javax.lang.model.** { *; }
-dontwarn javax.lang.model.**

# Keep error-prone annotations
-keep class com.google.errorprone.** { *; }
-dontwarn com.google.errorprone.**

# Preserve line numbers for debugging
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
