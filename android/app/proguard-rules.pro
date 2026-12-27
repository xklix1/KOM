# Flutter wrapper & native engine
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Google Play Billing Client (in_app_purchase)
-keep class com.android.billingclient.** { *; }
-dontwarn com.android.billingclient.**

# Unity Ads SDK & Flutter plugin
-keep class com.unity3d.** { *; }
-dontwarn com.unity3d.**
-keep class com.rebeloid.unity_ads.** { *; }
-dontwarn com.rebeloid.unity_ads.**

# Kotlin / Java serialization support
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keepclassmembers class * {
    @androidx.annotation.Keep *;
}
