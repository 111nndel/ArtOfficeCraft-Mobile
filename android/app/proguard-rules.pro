# The locally built ONNX Runtime JAR has no AAR consumer rules. JNI looks up
# these classes, constructors, and fields by their original names.
-keep class ai.onnxruntime.** { *; }
