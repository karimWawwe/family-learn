import 'voice_bridge_stub.dart' if (dart.library.js_interop) 'voice_bridge_web.dart' as impl;

/// A recorded clip: audio type + base64 bytes.
class VoiceClip {
  const VoiceClip(this.mime, this.data);
  final String mime;
  final String data;
}

/// Microphone recording and clip playback (web/speech_bridge.js -> window.flVoice).
abstract class VoiceBridge {
  bool get recordSupported;

  /// Opens the microphone and starts recording. Throws the error code (String)
  /// when the microphone is refused or missing.
  Future<void> start();

  /// Stops and returns the recording (null when nothing was recorded).
  Future<VoiceClip?> stop();

  /// Plays a clip; completes when it ends (or fails).
  Future<void> play(VoiceClip clip);

  void stopPlay();

  /// Call from a tap so the phone allows sound later.
  void unlock();
}

VoiceBridge createVoiceBridge() => impl.createVoiceBridge();
