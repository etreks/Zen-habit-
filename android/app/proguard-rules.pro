# Keep Habit Chats Activity and Home Screen Widget provider
-keep class com.zen.generalized.** { *; }

# Keep Flutter wrapper & plugin classes
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }
-keep class eu.simonbinder.sqlite3_flutter_libs.** { *; }
-keep class com.mr.flutter.plugin.filepicker.** { *; }

# Keep flutter_local_notifications receivers, models & Gson serialization
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class sun.misc.Unsafe { *; }
-keep class com.google.gson.** { *; }
-keep class * implements com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# Keep Google Sign-In / Play Services auth classes
-keep class com.google.android.gms.auth.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Flutter embedding references optional Play Core deferred components
-dontwarn com.google.android.play.core.**
