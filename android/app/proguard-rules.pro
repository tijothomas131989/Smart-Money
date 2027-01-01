# Smart Money ProGuard / R8 rules for Play Store release builds

# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Keep biometric / FragmentActivity callbacks
-keep class androidx.biometric.** { *; }
-keep class androidx.fragment.app.** { *; }

# Keep SQLite / plugin classes
-keep class com.tekartik.sqflite.** { *; }
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# Suppress optional Play Core deferred-component references unused by this app
-dontwarn com.google.android.play.core.**

# Suppress harmless missing optional classes in transitive deps
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
