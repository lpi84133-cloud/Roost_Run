# Flutter engine + plugin surface — must not be stripped.
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**

# Firebase / Google Play services types referenced via reflection.
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# AppsFlyer surfaces attribution callbacks reflectively.
-keep class com.appsflyer.** { *; }
-dontwarn com.appsflyer.**

# WebView JavaScript bridge callbacks.
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Kotlin metadata for reflection-heavy libraries.
-keep class kotlin.Metadata { *; }
-keepattributes *Annotation*, InnerClasses, EnclosingMethod, Signature, Exceptions
