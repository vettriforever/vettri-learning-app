# google_mlkit_text_recognition references every ML Kit script recognizer,
# but the app bundles only the Latin one (question-paper OCR). Without these
# rules R8 fails the release build on the missing optional classes.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
