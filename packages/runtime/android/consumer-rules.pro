# JNI_OnLoad resolves these classes and registers their native methods by name, including
# diagnostics even when no Java/Kotlin caller uses it. Keep both classes and method names.
-keep class dev.rustjsilab.rnrs.RnrsRuntimeScope { native <methods>; }
-keep class dev.rustjsilab.rnrs.RnrsPlatform { native <methods>; }
-keep class dev.rustjsilab.rnrs.RnrsScopeDiagnostics { native <methods>; }
