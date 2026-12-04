import 'package:flutter/services.dart';

const dictationChannel = MethodChannel('omni/dictation');

/// A single native recognition session. The editor only receives text.
class AndroidDictation {
  static int _nextId = 0;
  int? _id;

  Future<String?> listen({
    required String language,
    required void Function(String) onPartial,
  }) async {
    final id = ++_nextId;
    _id = id;
    dictationChannel.setMethodCallHandler((call) async {
      if (_id == id && call.method == 'partial') {
        if (call.arguments case {'id': final int session, 'text': String text}
            when session == id) {
          onPartial(text);
        }
      }
    });
    try {
      final result = await dictationChannel.invokeMethod<String>('listen', {
        'id': id,
        'language': language,
      });
      return _id == id ? result : null;
    } finally {
      if (_id == id) _id = null;
      if (_nextId == id) dictationChannel.setMethodCallHandler(null);
    }
  }

  Future<void> stop() async {
    if (_id case final int id) {
      await dictationChannel.invokeMethod<void>('stop', {'id': id});
    }
  }

  Future<void> cancel() async {
    final id = _id;
    if (id == null) return;
    _id = null;
    try {
      await dictationChannel.invokeMethod<void>('cancel', {'id': id});
    } on PlatformException {
      // The platform may have ended the session already.
    } on MissingPluginException {
      // The platform service may be unavailable.
    }
  }
}
