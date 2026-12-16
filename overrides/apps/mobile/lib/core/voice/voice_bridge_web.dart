import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'voice_bridge.dart';

VoiceBridge createVoiceBridge() => _WebVoice();

@JS('flVoice')
external _Js? get _flVoice;

extension type _Js._(JSObject _) implements JSObject {
  external bool recordSupported();
  external void start(JSFunction cb);
  external void stop();
  external void play(String mime, String b64, JSFunction onEnd);
  external void stopPlay();
  external void unlock();
}

class _WebVoice implements VoiceBridge {
  Completer<void>? _started;
  Completer<VoiceClip?>? _done;

  _Js? get _b {
    try {
      return _flVoice;
    } catch (_) {
      return null;
    }
  }

  @override
  bool get recordSupported {
    try {
      return _b?.recordSupported() ?? false;
    } catch (_) {
      return false;
    }
  }

  void _event(String type, String data) {
    switch (type) {
      case 'started':
        if (_started?.isCompleted == false) _started!.complete();
      case 'error':
        if (_started?.isCompleted == false) _started!.completeError(data);
        if (_done?.isCompleted == false) _done!.complete(null);
      case 'done':
        VoiceClip? clip;
        try {
          final j = jsonDecode(data) as Map;
          final d = '${j['data'] ?? ''}';
          if (d.isNotEmpty) clip = VoiceClip('${j['mime'] ?? 'audio/mp4'}', d);
        } catch (_) {}
        if (_done?.isCompleted == false) _done!.complete(clip);
    }
  }

  @override
  Future<void> start() {
    final b = _b;
    if (b == null) return Future.error('not-supported');
    final s = Completer<void>();
    _started = s;
    _done = Completer<VoiceClip?>();
    void onEvent(JSString type, JSString data) => _event(type.toDart, data.toDart);
    b.start(onEvent.toJS);
    return s.future.timeout(const Duration(seconds: 20), onTimeout: () => throw 'timeout');
  }

  @override
  Future<VoiceClip?> stop() {
    final b = _b;
    final d = _done;
    if (b == null || d == null) return Future.value(null);
    b.stop();
    return d.future.timeout(const Duration(seconds: 10), onTimeout: () => null);
  }

  @override
  Future<void> play(VoiceClip clip) {
    final b = _b;
    if (b == null) return Future.value();
    final done = Completer<void>();
    void end() {
      if (!done.isCompleted) done.complete();
    }

    try {
      b.play(clip.mime, clip.data, end.toJS);
    } catch (_) {
      end();
    }
    return done.future.timeout(const Duration(seconds: 90), onTimeout: () {});
  }

  @override
  void stopPlay() {
    try {
      _b?.stopPlay();
    } catch (_) {}
  }

  @override
  void unlock() {
    try {
      _b?.unlock();
    } catch (_) {}
  }
}
