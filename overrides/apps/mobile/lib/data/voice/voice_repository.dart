import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/voice/voice_bridge.dart';
import '../../domain/account.dart';

/// «سجّل بصوتك»: the parent's own recordings of the lesson words and sentences.
/// Key = '<ar|en>:<text as spoken in the lesson>'.
abstract class VoiceRepository {
  /// Keys that have a recording in this family.
  Future<Set<String>> keys();

  Future<VoiceClip?> get(String key);

  /// Parent only.
  Future<void> save(String key, VoiceClip clip);

  /// Parent only.
  Future<void> delete(String key);
}

String voiceKey(String lang, String text) => '$lang:${text.trim()}';

class SupabaseVoiceRepository implements VoiceRepository {
  SupabaseVoiceRepository(this._client);

  final SupabaseClient _client;

  Future<Object?> _rpc(String fn, [Map<String, dynamic>? params]) async {
    try {
      return await _client.rpc(fn, params: params).timeout(const Duration(seconds: 30));
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.message.contains('Could not find the function')) {
        throw AuthFailure('unit_not_installed', e.message);
      }
      throw AuthFailure(AuthFailure.known.contains(e.message) ? e.message : 'unknown', e.message);
    } on TimeoutException {
      throw const AuthFailure('network');
    } catch (e) {
      if (e is AuthFailure) rethrow;
      throw AuthFailure('network', e.toString());
    }
  }

  @override
  Future<Set<String>> keys() async {
    final r = await _rpc('voice_list');
    return {for (final it in (r as List? ?? const []).cast<Map>()) '${it['key']}'};
  }

  @override
  Future<VoiceClip?> get(String key) async {
    final r = await _rpc('voice_get', {'p_key': key});
    if (r is! Map) return null;
    final d = '${r['data'] ?? ''}';
    return d.isEmpty ? null : VoiceClip('${r['mime'] ?? 'audio/mp4'}', d);
  }

  @override
  Future<void> save(String key, VoiceClip clip) =>
      _rpc('voice_save', {'p_key': key, 'p_mime': clip.mime, 'p_data': clip.data});

  @override
  Future<void> delete(String key) => _rpc('voice_delete', {'p_key': key});
}

class DemoVoiceRepository implements VoiceRepository {
  final Map<String, VoiceClip> _clips = {};

  @override
  Future<Set<String>> keys() async => _clips.keys.toSet();

  @override
  Future<VoiceClip?> get(String key) async => _clips[key];

  @override
  Future<void> save(String key, VoiceClip clip) async => _clips[key] = clip;

  @override
  Future<void> delete(String key) async => _clips.remove(key);
}
