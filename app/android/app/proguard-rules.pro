# ML Kit text recognition (PAY-03 screenshot OCR) only ships the Latin
# model; the plugin still references the other scripts' option classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# SEC-01: no debug/verbose/info logcat output from app code in release.
-assumenosideeffects class android.util.Log {
    public static int d(...);
    public static int v(...);
    public static int i(...);
}
