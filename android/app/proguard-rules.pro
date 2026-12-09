# Reglas para la versión release (APK firmado).
# flutter_local_notifications guarda los recordatorios con Gson:
# sin estas reglas, R8 podría romperlos al optimizar.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
