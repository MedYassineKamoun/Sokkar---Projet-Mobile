# Regles R8 pour la version publiee.
#
# R8 retire le code qu'il ne voit appele nulle part. Il ne voit pas les
# appels par reflexion : sans ces regles, la construction passe et
# l'application plante a l'execution, ce qui est le pire des deux mondes.

# flutter_local_notifications serialise ses rappels programmes avec Gson.
# Gson lit les champs par reflexion ; renommes, les rappels ne se
# rechargent plus apres un redemarrage du telephone.
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}

# Le moteur Flutter et ses greffons sont appeles depuis le code natif.
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Classes de date fournies par le desugaring, utilisees par les rappels.
-dontwarn java.time.**
-dontwarn javax.annotation.**

# Le moteur Flutter sait charger des morceaux d'application a la demande
# depuis le Play Store. Nous n'utilisons pas cette fonction, donc la
# bibliotheque de Google n'est pas la — mais R8 voit les references et
# refuse de construire. Sans ces deux lignes, `isMinifyEnabled = true`
# fait echouer la construction avec « Missing class
# com.google.android.play.core.splitcompat.SplitCompatApplication ».
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
