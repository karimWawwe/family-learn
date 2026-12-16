import 'voice_bridge.dart';

VoiceBridge createVoiceBridge() => _NoVoice();

class _NoVoice implements VoiceBridge {
  @override
  bool get recordSupported => false;
  @override
  Future<void> start() async => throw 'not-supported';
  @override
  Future<VoiceClip?> stop() async => null;
  @override
  Future<void> play(VoiceClip clip) async {}
  @override
  void stopPlay() {}
  @override
  void unlock() {}
}
