# Regras extras da compilação de release (o Flutter inclui este arquivo automaticamente).
#
# ML Kit (reconhecimento facial): a biblioteca registra e carrega componentes por reflexão. Sem
# estas regras, o R8 remove partes dela e a análise do quadro da câmera falha com
# "NullPointerException ... getClass() on a null object reference" (InputImageConverterError).
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class com.google.android.odml.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.internal.mlkit_**
