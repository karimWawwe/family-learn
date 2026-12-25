import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/voice/voice_bridge.dart';
import '../data/voice/voice_repository.dart';
import '../domain/literacy.dart';

final voiceRepositoryProvider = Provider<VoiceRepository>(
    (ref) => Env.hasSupabase ? SupabaseVoiceRepository(Supabase.instance.client) : DemoVoiceRepository());

final voiceBridgeProvider = Provider<VoiceBridge>((ref) => createVoiceBridge());

final parentVoiceProvider = Provider<ParentVoice>((ref) => ParentVoice(ref.watch(voiceRepositoryProvider), ref.watch(voiceBridgeProvider)));

/// Plays the parent's recording of a text when there is one.
/// Keeps the list of recorded keys and the clips already fetched in memory.
class ParentVoice {
  ParentVoice(this.repo, this.bridge);

  final VoiceRepository repo;
  final VoiceBridge bridge;
  Set<String>? _keys;
  DateTime? _keysAt;
  final Map<String, VoiceClip> _cache = {};

  static String langCode(LitLang l) => l == LitLang.ar ? 'ar' : 'en';

  Future<Set<String>> keys({bool fresh = false}) async {
    final old = _keysAt;
    if (!fresh && _keys != null && old != null && DateTime.now().difference(old).inMinutes < 2) return _keys!;
    try {
      _keys = await repo.keys();
      _keysAt = DateTime.now();
    } catch (_) {
      _keys ??= {};
    }
    return _keys!;
  }

  /// False when it is already known that there is no recording (answers at once,
  /// so the device voice can still start inside the tap on iPhone).
  bool mayHave(LitLang lang, String text) {
    final k = _keys;
    return k == null || k.contains(voiceKey(langCode(lang), text));
  }

  /// Fetches the clip ahead of time (so a tap plays at once).
  Future<VoiceClip?> prefetch(LitLang lang, String text) async {
    final k = voiceKey(langCode(lang), text);
    final hit = _cache[k];
    if (hit != null) return hit;
    if (!(await keys()).contains(k)) return null;
    try {
      final c = await repo.get(k);
      if (c != null) _cache[k] = c;
      return c;
    } catch (_) {
      return null;
    }
  }

  /// True when the parent's recording was played (false: use the device voice).
  Future<bool> play(LitLang lang, String text) async {
    bridge.unlock();
    final c = _cache[voiceKey(langCode(lang), text)] ?? await prefetch(lang, text);
    if (c == null) return false;
    await bridge.play(c);
    return true;
  }

  void stop() => bridge.stopPlay();

  /// After the parent saves or deletes a recording.
  void changed(String key, VoiceClip? clip) {
    if (clip == null) {
      _cache.remove(key);
      _keys?.remove(key);
    } else {
      _cache[key] = clip;
      _keys?.add(key);
    }
  }
}

/// Every text the «القراءة والكتابة» section reads aloud, by lesson.
class VoiceLine {
  const VoiceLine(this.lessonId, this.lessonTitle, this.text);
  final String lessonId;
  final String lessonTitle;
  final String text;
}

List<VoiceLine> voiceLinesFor(LitLang lang) {
  final seen = <String>{};
  final out = <VoiceLine>[];
  for (final t in allLitTracks.where((t) => t.lang == lang)) {
    for (final l in t.lessons) {
      for (final s in l.story) {
        if (seen.add(s.trim())) out.add(VoiceLine(l.id, l.title, s.trim()));
      }
      for (final e in l.exercises) {
        if (e.kind != LitKind.listenPick && e.kind != LitKind.dictation && e.kind != LitKind.build) continue;
        final s = e.spoken.trim();
        if (s.isNotEmpty && seen.add(s)) out.add(VoiceLine(l.id, l.title, s));
      }
    }
  }
  return out;
}
