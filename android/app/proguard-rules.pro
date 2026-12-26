# Tesseract's native code finds these classes, their fields and methods by
# name (TextReader.kt), and the library brings no rules of its own.
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }
