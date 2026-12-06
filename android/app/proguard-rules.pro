# The locally compiled ONNX Runtime JNI bridge looks up these Java classes
# and constructors by their original binary names (FindClass/GetMethodID).
# The plain Java JAR has no AAR consumer rules. Preserve its JNI ABI in R8.
-keep class ai.onnxruntime.** { *; }
