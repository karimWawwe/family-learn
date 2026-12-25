import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/speech/speech_engine.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/account_widgets.dart';
import '../../core/widgets/bi_text.dart';
import '../../data/literacy/handwriting_reader.dart';
import '../../domain/account.dart';
import '../../domain/ar_speech.dart';
import '../../domain/literacy.dart';
import '../../state/account.dart';
import '../../state/literacy.dart';
import '../../state/session.dart';
import '../../state/speak_game.dart' show speechEngineProvider;
import '../../state/voice.dart';
import '../sheets/sheets_screens.dart';
import '../speak_game/pronunciation.dart';

// «القراءة والكتابة» — a page for every child: letters and sounds, building
// words, reading aloud, short stories, dictation (إملاء) and pronunciation, in
// Arabic (right to left) and English (left to right). Progress and mistakes
// are saved per child; the parent sees them on the child's report.

const literacyRoute = '/literacy';
String literacyLessonRoute(String lessonId) => '/literacy/lesson/${Uri.encodeComponent(lessonId)}';
String literacyReviewRoute(String lang) => '/literacy/review/$lang';

const _arColor = Color(0xFF0B6E4F);
const _enColor = Color(0xFF3A86FF);
const _good = Color(0xFF1E9E5A);
const _bad = Color(0xFFD64545);
const _gold = Color(0xFFF2B400);

Color _langColor(LitLang l) => l == LitLang.ar ? _arColor : _enColor;
TextDirection _dir(LitLang l) => l == LitLang.ar ? TextDirection.rtl : TextDirection.ltr;
String _voice(LitLang l) => l == LitLang.ar ? 'ar-SA' : 'en-US';

String _stars(int n, [int of = 3]) => '${'⭐' * n}${'☆' * (of - n).clamp(0, 3).toInt()}';

// ============================================================ home card
/// Card on a child's home screen.
class LiteracyHomeCard extends ConsumerWidget {
  const LiteracyHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(currentProfileProvider);
    if (p == null || !p.isChild) return const SizedBox.shrink();
    final ar = context.s.isArabic;
    final st = ref.watch(literacyProvider).valueOrNull;
    final tracks = litTracksFor(p);
    final total = tracks.fold<int>(0, (n, t) => n + t.lessons.length);
    final done = st == null ? 0 : tracks.fold<int>(0, (n, t) => n + st.doneIn(t));
    final stars = st == null ? 0 : tracks.fold<int>(0, (n, t) => n + st.starsIn(t));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => context.push(literacyRoute),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFF7B2CBF), Color(0xFFFF8C42)]),
          ),
          child: Row(
            children: [
              const Text('📖', style: TextStyle(fontSize: 42)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BiText(bi('Reading & writing', 'القراءة والكتابة'),
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 2),
                    Text(
                      st == null
                          ? (ar ? 'حروف، كلمات، قصص، إملاء ونطق — عربي وإنجليزي' : 'Letters, words, stories, spelling & speaking')
                          : (ar ? 'أنهيت $done من $total درس · ⭐ $stars' : '$done of $total lessons · ⭐ $stars'),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, color: Colors.white, size: 40),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================ child page
class LiteracyHomeScreen extends ConsumerWidget {
  const LiteracyHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(currentProfileProvider);
    final ar = context.s.isArabic;
    if (p == null) return const AccountScaffold(body: SizedBox.shrink());
    final async = ref.watch(literacyProvider);
    final st = async.valueOrNull ?? const LiteracyState();
    final tracks = litTracksFor(p);
    final notInstalled = async.error is AuthFailure && (async.error! as AuthFailure).code == 'unit_not_installed';

    return DefaultTabController(
      length: tracks.length,
      child: AccountScaffold(
        title: bi('Reading & writing — ${p.displayName}', 'القراءة والكتابة — ${p.displayName}'),
        body: Column(
          children: [
            TabBar(
              labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              tabs: [
                for (final t in tracks) Tab(text: t.lang == LitLang.ar ? 'العربية 🇴🇲' : 'English 🇬🇧'),
              ],
            ),
            if (async.isLoading && async.valueOrNull == null) const LinearProgressIndicator(),
            if (async.hasError)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Card(
                  color: const Color(0xFFFFF1F0),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(notInstalled
                        ? (ar ? 'القسم لم يُفعَّل في قاعدة البيانات بعد.' : 'This section is not installed in the database yet.')
                        : (ar ? 'تعذّر تحميل التقدّم. اسحب للتحديث.' : 'Could not load progress. Pull to refresh.')),
                  ),
                ),
              ),
            Expanded(
              child: TabBarView(
                children: [for (final t in tracks) _TrackView(track: t, st: st)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackView extends ConsumerWidget {
  const _TrackView({required this.track, required this.st});

  final LitTrack track;
  final LiteracyState st;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = track.lang;
    final isAr = lang == LitLang.ar;
    final color = _langColor(lang);
    final mistakes = st.mistakes(lang);
    final done = st.doneIn(track), total = track.lessons.length;

    return Directionality(
      textDirection: _dir(lang),
      child: RefreshIndicator(
        onRefresh: () async {
          try {
            await ref.refresh(literacyProvider.future);
          } catch (_) {}
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(isAr ? 'تقدّمك في العربية' : 'Your English progress',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: color)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: total == 0 ? 0.0 : done / total,
                      minHeight: 12,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.15),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(isAr ? 'أنهيت $done من $total درس · ⭐ ${st.starsIn(track)} من ${total * 3}' : '$done of $total lessons · ⭐ ${st.starsIn(track)} of ${total * 3}'),
                  if (mistakes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: AppTokens.warn),
                      onPressed: () => context.push(literacyReviewRoute(isAr ? 'ar' : 'en')),
                      icon: const Icon(Icons.replay),
                      label: Text(isAr ? 'راجع أخطاءك (${mistakes.length})' : 'Review your mistakes (${mistakes.length})'),
                    ),
                  ],
                ],
              ),
            ),
            if (isAr) const SheetsCard(subject: SheetsSubject.arabic, padding: EdgeInsets.only(top: 12)),
            for (final u in track.units) ...[
              const SizedBox(height: 18),
              BiText(bi('${u.emoji}  ${u.titleEn}', u.titleAr), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              const SizedBox(height: 8),
              for (var i = 0; i < u.lessons.length; i++) _LessonTile(lesson: u.lessons[i], open: st.isOpen(u, i), stars: st.starsOf(u.lessons[i].id)),
            ],
          ],
        ),
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({required this.lesson, required this.open, required this.stars});

  final LitLesson lesson;
  final bool open;
  final int stars;

  @override
  Widget build(BuildContext context) {
    final isAr = lesson.lang == LitLang.ar;
    final color = _langColor(lesson.lang);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: open,
        leading: CircleAvatar(
          backgroundColor: open ? color.withValues(alpha: 0.15) : Colors.black12,
          child: Text(open ? lesson.emoji : '🔒', style: const TextStyle(fontSize: 22)),
        ),
        title: Text(lesson.title, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(open
            ? (stars > 0 ? _stars(stars) : (isAr ? '${lesson.exercises.length} تمارين' : '${lesson.exercises.length} exercises'))
            : (isAr ? 'أنهِ الدرس السابق ليفتح' : 'Finish the lesson before to open it')),
        trailing: Icon(stars > 0 ? Icons.check_circle : Icons.play_arrow_rounded, color: stars > 0 ? _good : color),
        onTap: open ? () => context.push(literacyLessonRoute(lesson.id)) : null,
      ),
    );
  }
}

// ============================================================ lesson player
/// One exercise to play: the lesson it belongs to and its index.
class _Task {
  const _Task(this.lesson, this.index);
  final LitLesson lesson;
  final int index;
  LitEx get ex => lesson.exercises[index];
  String get id => lesson.exId(index);
}

class LiteracyLessonScreen extends ConsumerStatefulWidget {
  const LiteracyLessonScreen({super.key, this.lessonId, this.reviewLang});

  /// A normal lesson ...
  final String? lessonId;

  /// ... or a review of the mistakes in one language ('ar' / 'en').
  final String? reviewLang;

  @override
  ConsumerState<LiteracyLessonScreen> createState() => _LiteracyLessonScreenState();
}

class _LiteracyLessonScreenState extends ConsumerState<LiteracyLessonScreen> {
  LitLesson? _lesson;
  final List<_Task> _queue = [];
  final Set<String> _firstTryDone = {};
  final Set<String> _wrongOnce = {};
  int _pos = 0;
  int _firstRight = 0;
  int _graded = 0;
  bool _storyDone = false;
  bool _finished = false;
  bool _saveWarned = false;
  int _stars = 0;
  bool _ready = false;

  bool get _isReview => widget.reviewLang != null;
  LitLang get _lang => _isReview ? (widget.reviewLang == 'en' ? LitLang.en : LitLang.ar) : (_lesson?.lang ?? LitLang.ar);

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(parentVoiceProvider).keys()); // know early which lines have a recording
    if (!_isReview) {
      final l = litLessonById(widget.lessonId ?? '');
      _lesson = l;
      if (l != null) {
        for (var i = 0; i < l.exercises.length; i++) {
          _queue.add(_Task(l, i));
        }
        _storyDone = !l.hasStory;
      }
      _ready = true;
    } else {
      _storyDone = true;
      _loadReview();
    }
  }

  Future<void> _loadReview() async {
    final p = ref.read(currentProfileProvider);
    if (p == null) return;
    try {
      final st = await ref.read(literacyRepositoryProvider).load(p);
      for (final id in st.mistakes(_lang).take(12)) {
        final hit = litExerciseById(id);
        if (hit != null) _queue.add(_Task(hit.$1, hit.$2));
      }
    } catch (_) {}
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _log(_Task t, bool correct, String answer) async {
    final p = ref.read(currentProfileProvider);
    if (p == null) return;
    try {
      await ref.read(literacyRepositoryProvider).logAnswer(p, t.id, correct: correct, answer: answer, expected: t.ex.answer);
    } catch (e) {
      if (!_saveWarned && mounted) {
        _saveWarned = true;
        final ar = context.s.isArabic;
        final notInstalled = e is AuthFailure && e.code == 'unit_not_installed';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(notInstalled
              ? (ar ? 'القسم لم يُفعَّل في قاعدة البيانات بعد.' : 'This section is not installed in the database yet.')
              : (ar ? 'تعذّر حفظ النتيجة، تأكد من الإنترنت.' : 'Could not save your result. Check the internet.')),
        ));
      }
    }
  }

  /// [correct] null = skipped (e.g. no microphone): not graded.
  void _answered(bool? correct, String answer) {
    final t = _queue[_pos];
    if (correct != null) {
      unawaited(_log(t, correct, answer));
      if (!_firstTryDone.contains(t.id)) {
        _firstTryDone.add(t.id);
        _graded++;
        if (correct) _firstRight++;
      }
      if (!correct && !_wrongOnce.contains(t.id)) {
        // Wrong answers come back once at the end of the lesson.
        _wrongOnce.add(t.id);
        _queue.add(t);
      }
    }
  }

  Future<void> _next() async {
    if (_pos + 1 < _queue.length) {
      setState(() => _pos++);
      return;
    }
    // finished
    _stars = litStars(_firstRight, _graded);
    final p = ref.read(currentProfileProvider);
    final l = _lesson;
    if (p != null && l != null && !_isReview) {
      try {
        await ref.read(literacyRepositoryProvider).finishLesson(p, l.id, _stars);
      } catch (_) {}
    }
    if (!mounted) return;
    ref.invalidate(literacyProvider);
    if (p != null) ref.invalidate(literacyForProvider(p.id));
    try {
      ref.read(speechEngineProvider).playSfx(Sfx.levelUp);
    } catch (_) {}
    if (mounted) setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    final lang = _lang;
    final isAr = lang == LitLang.ar;
    final title = _isReview ? bi('Review mistakes', 'مراجعة الأخطاء') : (_lesson?.title ?? '');
    Widget body;
    if (!_ready) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!_isReview && _lesson == null) {
      body = Center(child: Text(isAr ? 'الدرس غير موجود.' : 'Lesson not found.'));
    } else if (_queue.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(isAr ? '🎉 لا توجد أخطاء للمراجعة. أحسنت!' : '🎉 No mistakes to review. Well done!',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        ),
      );
    } else if (!_storyDone) {
      body = _StoryView(lesson: _lesson!, onDone: () => setState(() => _storyDone = true));
    } else if (_finished) {
      body = _FinishView(
        lang: lang,
        stars: _isReview ? null : _stars,
        right: _firstRight,
        total: _graded,
        onAgain: _isReview
            ? null
            : () => setState(() {
                  _pos = 0;
                  _firstRight = 0;
                  _graded = 0;
                  _firstTryDone.clear();
                  _wrongOnce.clear();
                  _queue.removeRange(_lesson!.exercises.length, _queue.length);
                  _finished = false;
                }),
      );
    } else {
      final t = _queue[_pos];
      body = Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (_pos + 1) / _queue.length,
                minHeight: 10,
                color: _langColor(lang),
                backgroundColor: _langColor(lang).withValues(alpha: 0.15),
              ),
            ),
          ),
          if (_isReview)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(t.lesson.title, style: TextStyle(color: context.colors.onSurfaceVariant)),
            ),
          Expanded(
            child: _ExerciseView(
              key: ValueKey('${t.id}#$_pos'),
              task: t,
              retry: _wrongOnce.contains(t.id) && _firstTryDone.contains(t.id) && _pos >= (_isReview ? _queue.length : _lesson!.exercises.length),
              onAnswer: _answered,
              onNext: _next,
            ),
          ),
        ],
      );
    }
    return AccountScaffold(title: title, body: Directionality(textDirection: _dir(lang), child: body));
  }
}

/// Plays the parent's own recording of [text] when there is one.
/// Returns null when the screen closed or the reading was stopped meanwhile.
Future<bool?> _playParentVoice(ParentVoice voice, LitLang lang, String text, bool Function() active) async {
  voice.bridge.unlock(); // still inside the tap
  final clip = await voice.prefetch(lang, text).timeout(const Duration(seconds: 4), onTimeout: () => null);
  if (!active()) return null;
  if (clip == null) return false;
  await voice.bridge.play(clip);
  return true;
}

// ============================================================ story
class _StoryView extends ConsumerStatefulWidget {
  const _StoryView({required this.lesson, required this.onDone});
  final LitLesson lesson;
  final VoidCallback onDone;

  @override
  ConsumerState<_StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends ConsumerState<_StoryView> {
  int? _reading;
  bool _stop = false;
  int _run = 0;
  late final SpeechEngine _engine;
  late final ParentVoice _voiceOf;

  void _silence() {
    _stop = true;
    _run++;
    _engine.stopSpeaking();
    _voiceOf.stop();
  }

  @override
  void initState() {
    super.initState();
    _engine = ref.read(speechEngineProvider);
    _voiceOf = ref.read(parentVoiceProvider);
  }

  @override
  void dispose() {
    try {
      _silence();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _read(int from, {bool all = false}) async {
    final engine = _engine;
    _silence();
    engine.unlockAudio();
    _stop = false;
    final run = _run;
    bool active() => mounted && !_stop && run == _run;
    final lang = widget.lesson.lang;
    for (var i = from; i < widget.lesson.story.length; i++) {
      if (!active()) break;
      setState(() => _reading = i);
      final line = widget.lesson.story[i];
      final own = _voiceOf.mayHave(lang, line) ? await _playParentVoice(_voiceOf, lang, line, active) : false;
      if (own == null) break;
      if (!own) {
        await engine.speak(lang == LitLang.ar ? arSpeechFor(line) : line, lang: _voice(lang), rate: 0.85, pitch: 1.0);
      }
      if (!all) break;
    }
    if (mounted && run == _run) setState(() => _reading = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.lesson;
    final isAr = l.lang == LitLang.ar;
    final color = _langColor(l.lang);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text('${l.emoji}  ${l.storyTitle}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color)),
        const SizedBox(height: 6),
        Text(isAr ? 'اقرأ القصة، واضغط على أي جملة لتسمعها.' : 'Read the story. Tap any sentence to hear it.',
            style: TextStyle(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < l.story.length; i++)
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _read(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: _reading == i ? color.withValues(alpha: 0.14) : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(l.story[i], style: const TextStyle(fontSize: 20, height: 1.7)),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: _reading == null
                  ? () => _read(0, all: true)
                  : () {
                      _silence();
                      setState(() => _reading = null);
                    },
              icon: Icon(_reading == null ? Icons.volume_up_rounded : Icons.stop_rounded),
              label: Text(_reading == null ? (isAr ? 'اقرأ لي القصة' : 'Read it to me') : (isAr ? 'إيقاف' : 'Stop')),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: () {
                _silence();
                widget.onDone();
              },
              icon: const Icon(Icons.quiz_rounded),
              label: Text(isAr ? 'ابدأ الأسئلة' : 'Start the questions'),
            ),
          ],
        ),
      ],
    );
  }
}

// ============================================================ one exercise
class _ExerciseView extends ConsumerStatefulWidget {
  const _ExerciseView({super.key, required this.task, required this.retry, required this.onAnswer, required this.onNext});

  final _Task task;
  final bool retry;
  final void Function(bool? correct, String answer) onAnswer;
  final Future<void> Function() onNext;

  @override
  ConsumerState<_ExerciseView> createState() => _ExerciseViewState();
}

class _ExerciseViewState extends ConsumerState<_ExerciseView> {
  late final SpeechEngine _engine;
  late final ParentVoice _voiceOf;
  int _run = 0;
  late final List<String> _options;
  late final List<String> _tiles;
  final List<int> _picked = []; // indexes into _tiles (build)
  final TextEditingController _typed = TextEditingController();
  String? _chosen;
  bool? _result; // null = not answered yet
  String _heard = '';
  bool _listening = false;
  int _speakTries = 0;
  String? _speakMsg;
  StreamSubscription<SpeechEvent>? _sub;
  Timer? _soft;
  Timer? _hard;
  final GlobalKey<_HandwritingPadState> _padKey = GlobalKey<_HandwritingPadState>();
  late bool _handMode;
  bool _reading = false;
  String? _handText;
  String? _handError;

  LitEx get ex => widget.task.ex;
  LitLang get lang => widget.task.lesson.lang;
  bool get isAr => lang == LitLang.ar;

  @override
  void initState() {
    super.initState();
    _engine = ref.read(speechEngineProvider);
    _voiceOf = ref.read(parentVoiceProvider);
    _handMode = true; // dictation (Arabic and English): write by hand by default
    _options = litShuffled(ex.options, widget.task.id);
    _tiles = litShuffled(ex.tiles, '${widget.task.id}t');
    if (ex.kind == LitKind.listenPick || ex.kind == LitKind.dictation || ex.kind == LitKind.build) {
      // play the word once when the exercise opens (after the first frame)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _play();
      });
    }
  }

  @override
  void dispose() {
    _soft?.cancel();
    _hard?.cancel();
    _sub?.cancel();
    try {
      _engine.cancel();
      _engine.stopSpeaking();
      _voiceOf.stop();
    } catch (_) {}
    _typed.dispose();
    super.dispose();
  }

  Future<void> _play({bool slow = false}) async {
    final run = ++_run;
    _engine.stopSpeaking();
    _voiceOf.stop();
    _engine.unlockAudio();
    if (_voiceOf.mayHave(lang, ex.spoken)) {
      final own = await _playParentVoice(_voiceOf, lang, ex.spoken, () => mounted && run == _run);
      if (own != false) return;
    }
    await _engine.speak(isAr ? arSpeechFor(ex.spoken) : ex.spoken,
        lang: _voice(lang), rate: slow ? (isAr ? 0.55 : 0.5) : (isAr ? 0.8 : 0.8), pitch: 1.0);
  }

  void _finish(bool? correct, String answer) {
    if (_result != null) return;
    widget.onAnswer(correct, answer);
    setState(() => _result = correct ?? true);
    try {
      if (correct == true) {
        _engine.playSfx(Sfx.success);
      } else if (correct == false) {
        _engine.playSfx(Sfx.tryAgain);
      }
    } catch (_) {}
  }

  // ---------------------------------------------------------------- speak
  Future<void> _listen() async {
    if (_listening) {
      _engine.stop();
      return;
    }
    if (!_engine.recognitionSupported) return;
    _engine.unlockAudio();
    _run++;
    _engine.stopSpeaking();
    _voiceOf.stop();
    setState(() {
      _listening = true;
      _heard = '';
      _speakMsg = null;
    });
    final seen = <SpeechAlt>[];
    final done = Completer<void>();
    final phrase = ex.answer.trim().contains(' ');
    _sub = _engine.listen(lang: _voice(lang), continuous: phrase).listen(
      (e) {
        switch (e.type) {
          case SpeechEventType.partial:
          case SpeechEventType.finalResult:
            if (e.alternatives.isNotEmpty) {
              seen.addAll(e.alternatives);
              if (mounted) setState(() => _heard = e.alternatives.first.text);
              if (e.type == SpeechEventType.finalResult && !phrase) _engine.stop();
            }
          case SpeechEventType.ended:
            if (!done.isCompleted) done.complete();
          case SpeechEventType.error:
          case SpeechEventType.sound:
          case SpeechEventType.started:
            break;
        }
      },
      onDone: () {
        if (!done.isCompleted) done.complete();
      },
    );
    _soft = Timer(Duration(seconds: phrase ? 10 : 6), _engine.stop);
    _hard = Timer(Duration(seconds: phrase ? 13 : 9), () {
      _engine.cancel();
      if (!done.isCompleted) done.complete();
    });
    await done.future;
    _soft?.cancel();
    _hard?.cancel();
    await _sub?.cancel();
    _sub = null;
    if (!mounted) return;
    final level = widget.task.lesson.id.contains('.y.') ? 0.72 : 0.8;
    final v = const PronunciationChecker().check(target: ex.answer, accepted: ex.accepted, alternatives: seen, strictness: level);
    _speakTries++;
    setState(() => _listening = false);
    if (v.result == SpeakResult.correct) {
      _finish(true, v.heard);
      return;
    }
    if (v.result == SpeakResult.unclear && v.heard.isEmpty) {
      setState(() => _speakMsg = isAr ? 'لم أسمع شيئًا، اقترب من الميكروفون وحاول مرة أخرى.' : 'I could not hear you. Come closer and try again.');
      _speakTries--;
      return;
    }
    if (_speakTries >= 2) {
      _finish(false, v.heard);
      return;
    }
    setState(() => _speakMsg = v.result == SpeakResult.close
        ? (isAr ? 'قريب جدًا! استمع مرة أخرى وحاول.' : 'So close! Listen again and try.')
        : (isAr ? 'حاول مرة أخرى، استمع أولًا ثم اقرأ.' : 'Try again: listen first, then read.'));
  }

  // ---------------------------------------------------------------- UI
  String get _defaultPrompt => switch (ex.kind) {
        LitKind.listenPick => isAr ? 'استمع واختر الإجابة' : 'Listen and choose',
        LitKind.build => isAr ? 'رتّب الحروف لتكوّن الكلمة' : 'Put the letters in order',
        LitKind.dictation => isAr ? 'استمع واكتب ما تسمعه' : 'Listen and write what you hear',
        LitKind.speak => isAr ? 'اقرأ بصوت واضح' : 'Read it aloud',
        LitKind.choice => isAr ? 'اختر الإجابة الصحيحة' : 'Choose the right answer',
      };

  /// Arabic help under English instructions (for children using the app in Arabic).
  String? get _helper {
    if (isAr || !context.s.isArabic) return null;
    return switch (ex.kind) {
      LitKind.listenPick => 'استمع واختر',
      LitKind.build => 'رتّب الحروف',
      LitKind.dictation => 'استمع واكتب',
      LitKind.speak => 'اضغط الميكروفون واقرأ',
      LitKind.choice => 'اختر الإجابة',
    };
  }

  Widget _speaker() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _langColor(lang), minimumSize: const Size(140, 56)),
            onPressed: () => _play(),
            icon: const Icon(Icons.volume_up_rounded, size: 30),
            label: Text(isAr ? 'استمع' : 'Listen', style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: () => _play(slow: true),
            icon: const Text('🐢', style: TextStyle(fontSize: 20)),
            label: Text(isAr ? 'ببطء' : 'Slow'),
          ),
        ],
      );

  Widget _optionButton(String o) {
    final answered = _result != null;
    final isRight = o == ex.answer;
    final isChosen = o == _chosen;
    Color? bg;
    if (answered && isRight) bg = _good.withValues(alpha: 0.18);
    if (answered && isChosen && !isRight) bg = _bad.withValues(alpha: 0.18);
    final short = o.characters.length <= 3;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          minimumSize: const Size.fromHeight(58),
          side: BorderSide(color: answered && (isRight || isChosen) ? (isRight ? _good : _bad) : context.colors.outlineVariant, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: answered
            ? null
            : () {
                setState(() => _chosen = o);
                _finish(o == ex.answer, o);
              },
        child: Text(o, textAlign: TextAlign.center, style: TextStyle(fontSize: short ? 30 : 19, fontWeight: FontWeight.w800, color: context.colors.onSurface)),
      ),
    );
  }

  Widget _buildArea() {
    final word = _picked.map((i) => _tiles[i]).join();
    final need = ex.answer.replaceAll(' ', '').characters.length;
    final answered = _result != null;
    return Column(
      children: [
        Container(
          constraints: const BoxConstraints(minHeight: 70),
          width: double.infinity,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: answered ? (_result! ? _good : _bad) : context.colors.outlineVariant, width: 2),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(word.isEmpty ? '…' : word, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 2)),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            for (var i = 0; i < _tiles.length; i++)
              SizedBox(
                width: 58,
                height: 58,
                child: FilledButton.tonal(
                  style: FilledButton.styleFrom(padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  onPressed: answered || _picked.contains(i) ? null : () => setState(() => _picked.add(i)),
                  child: Text(_tiles[i], style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (!answered)
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _picked.isEmpty ? null : () => setState(() => _picked.removeLast()),
                  icon: const Icon(Icons.backspace_outlined),
                  label: Text(isAr ? 'امسح' : 'Undo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: _picked.length < need ? null : () => _finish(word == ex.answer.replaceAll(' ', ''), word),
                  child: Text(isAr ? 'تحقّق' : 'Check'),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _dictationArea() {
    final answered = _result != null;
    final written = _handMode ? (_handText ?? '') : _typed.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!answered && litDictationTwin(widget.task.lesson.id) != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Center(
              child: OutlinedButton.icon(
                onPressed: _reading ? null : () => context.go(literacyLessonRoute(litDictationTwin(widget.task.lesson.id)!)),
                icon: const Icon(Icons.translate_rounded),
                label: Text(isAr ? 'English إملاء بالإنجليزي' : 'إملاء بالعربي Arabic'),
              ),
            ),
          ),
        if (!answered)
          Center(
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, icon: const Icon(Icons.draw_rounded), label: Text(isAr ? 'بيدي' : 'By hand')),
                ButtonSegment(value: false, icon: const Icon(Icons.keyboard_rounded), label: Text(isAr ? 'لوحة المفاتيح' : 'Keyboard')),
              ],
              selected: {_handMode},
              onSelectionChanged: _reading ? null : (v) => setState(() => _handMode = v.first),
            ),
          ),
        if (!answered) const SizedBox(height: 12),
        if (_handMode && !answered) ...[
          // Big writing box: about half the screen, so the tools below sit at the bottom of the page.
          _HandwritingPad(
            key: _padKey,
            lang: lang,
            enabled: !_reading,
            height: (MediaQuery.sizeOf(context).height * 0.5).clamp(280.0, 560.0).toDouble(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 54,
            child: Row(
              children: [
                Expanded(child: _padTool(Icons.undo_rounded, isAr ? 'تراجع' : 'Undo', _reading ? null : () => _padKey.currentState?.undo())),
                const SizedBox(width: 8),
                Expanded(child: _padTool(Icons.delete_outline_rounded, isAr ? 'امسح' : 'Clear', _reading ? null : () => _padKey.currentState?.clear())),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                    onPressed: _reading ? null : _checkHand,
                    icon: _reading
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.check_rounded),
                    label: Text(_reading ? (isAr ? 'أقرأ خطّك…' : 'Reading…') : (isAr ? 'تحقّق' : 'Check'),
                        maxLines: 1, softWrap: false, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          ),
          if (_handError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_handError!, textAlign: TextAlign.center, style: const TextStyle(color: AppTokens.bad, fontWeight: FontWeight.w700)),
            ),
        ],
        if (!_handMode) ...[
          TextField(
            controller: _typed,
            enabled: !answered,
            autocorrect: false,
            enableSuggestions: false,
            textDirection: _dir(lang),
            textAlign: isAr ? TextAlign.right : TextAlign.left,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: isAr ? 'اكتب هنا…' : 'Type here…',
            ),
            onSubmitted: (_) {
              if (_typed.text.trim().isNotEmpty) _checkTyped();
            },
          ),
          const SizedBox(height: 12),
          if (!answered)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _typed,
              builder: (_, v, __) => FilledButton(
                onPressed: v.text.trim().isEmpty ? null : _checkTyped,
                child: Text(isAr ? 'تحقّق' : 'Check'),
              ),
            ),
        ],
        if (answered) ...[
          const SizedBox(height: 6),
          _LetterDiffView(written: written, answer: ex.answer, lang: lang, right: _result == true, byHand: _handMode),
        ],
      ],
    );
  }

  /// Small tool button (undo / clear): icon above a one-line label, never wraps.
  Widget _padTool(IconData icon, String label, VoidCallback? onTap) => OutlinedButton(
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size.fromHeight(54)),
        onPressed: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 20),
            const SizedBox(width: 4),
            Text(label, maxLines: 1, softWrap: false),
          ]),
        ),
      );

  Future<void> _checkHand() async {
    final pad = _padKey.currentState;
    if (pad == null || pad.isEmpty) {
      setState(() => _handError = isAr ? 'اكتب أولًا بإصبعك في المربع.' : 'Write with your finger in the box first.');
      return;
    }
    final p = ref.read(currentProfileProvider);
    if (p == null) return;
    setState(() {
      _reading = true;
      _handError = null;
    });
    try {
      final text = await ref.read(handwritingReaderProvider).read(p, pad.toInk(), lang);
      if (!mounted) return;
      if (text.isEmpty) {
        setState(() {
          _reading = false;
          _handError = isAr ? 'لم أستطع قراءة الخط، اكتب بحجم أكبر وحاول مرة أخرى.' : 'I could not read it. Write bigger and try again.';
        });
        return;
      }
      setState(() {
        _reading = false;
        _handText = text;
      });
      _finish(litTypedRight(text, ex.answer, lang), text);
    } catch (e) {
      if (!mounted) return;
      final code = e is AuthFailure ? e.code : 'ai_error';
      setState(() {
        _reading = false;
        _handError = switch (code) {
          'network' => isAr ? 'لا يوجد اتصال بالإنترنت. حاول مرة أخرى.' : 'No internet connection. Try again.',
                    _ => isAr ? 'تعذّرت قراءة الخط الآن. حاول مرة أخرى.' : 'Could not read the handwriting now. Try again.',
        };
      });
    }
  }

  void _checkTyped() => _finish(litTypedRight(_typed.text, ex.answer, lang), _typed.text.trim());

  Widget _speakArea() {
    final supported = _engine.recognitionSupported;
    final answered = _result != null;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: _langColor(lang).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(18)),
          child: Text(ex.answer, textAlign: TextAlign.center, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.5)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _listening ? null : () => _play(),
          icon: const Icon(Icons.volume_up_rounded),
          label: Text(isAr ? 'استمع للنطق الصحيح' : 'Hear it first'),
        ),
        const SizedBox(height: 14),
        if (!answered && supported)
          GestureDetector(
            onTap: _listen,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _listening ? _bad : _langColor(lang),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))],
              ),
              child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 52),
            ),
          ),
        if (!answered && supported)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_listening ? (isAr ? 'أنا أسمعك…' : 'Listening…') : (isAr ? 'اضغط وتكلّم' : 'Tap and speak')),
          ),
        if (_heard.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('${isAr ? 'سمعت' : 'I heard'}: «$_heard»', style: TextStyle(color: context.colors.onSurfaceVariant)),
          ),
        if (_speakMsg != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_speakMsg!, textAlign: TextAlign.center, style: const TextStyle(color: AppTokens.warn, fontWeight: FontWeight.w700)),
          ),
        if (!answered && !supported) ...[
          Text(isAr ? 'الميكروفون غير متاح على هذا الجهاز. اقرأها بصوت عالٍ أمام أحد والديك.' : 'The microphone is not available here. Read it aloud to a parent.',
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          FilledButton(onPressed: () => _finish(null, ''), child: Text(isAr ? 'قرأتها ✓' : 'I read it ✓')),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final answered = _result != null;
    final prompt = ex.prompt.isEmpty ? _defaultPrompt : ex.prompt;
    final helper = _helper;
    final hasAudio = ex.kind == LitKind.listenPick || ex.kind == LitKind.dictation || ex.kind == LitKind.build;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (widget.retry)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(isAr ? '🔁 لنحاول هذا مرة أخرى' : '🔁 Let\'s try this one again',
                style: const TextStyle(color: AppTokens.warn, fontWeight: FontWeight.w800)),
          ),
        Text(prompt, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        if (helper != null) Text(helper, textDirection: TextDirection.rtl, style: TextStyle(color: context.colors.onSurfaceVariant)),
        if (ex.emoji.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Center(child: Text(ex.emoji, style: const TextStyle(fontSize: 64))),
          )
        else
          const SizedBox(height: 14),
        if (hasAudio) ...[
          _speaker(),
          if (!_engine.ttsSupported)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(isAr ? 'الصوت غير متاح هنا: ${ex.spoken}' : 'Sound is not available here: ${ex.spoken}', textAlign: TextAlign.center),
            ),
          if (isAr && _engine.ttsSupported && !_engine.hasVoice('ar-SA'))
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'لنطق عربي صحيح: الإعدادات ← تسهيلات الاستخدام ← المحتوى المنطوق ← الأصوات ← العربية، ونزّل صوت «مجيد» أو «ليلى».',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: AppTokens.warn),
              ),
            ),
          const SizedBox(height: 16),
        ],
        switch (ex.kind) {
          LitKind.listenPick || LitKind.choice => Column(children: [for (final o in _options) _optionButton(o)]),
          LitKind.build => _buildArea(),
          LitKind.dictation => _dictationArea(),
          LitKind.speak => _speakArea(),
        },
        if (answered) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: (_result! ? _good : _bad).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_result! ? (isAr ? '✅ أحسنت!' : '✅ Well done!') : (isAr ? '💡 الإجابة الصحيحة:' : '💡 The right answer:'),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _result! ? _good : _bad)),
                if (!_result!) Text(ex.answer, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                if (ex.note.isNotEmpty) ...[const SizedBox(height: 6), Text(ex.note)],
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: _langColor(lang)),
            onPressed: () => widget.onNext(),
            icon: Icon(isAr ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded),
            label: Text(isAr ? 'التالي' : 'Next', style: const TextStyle(fontSize: 18)),
          ),
        ],
      ],
    );
  }
}

// ============================================================ finish
class _FinishView extends StatelessWidget {
  const _FinishView({required this.lang, required this.stars, required this.right, required this.total, this.onAgain});

  final LitLang lang;
  final int? stars;
  final int right;
  final int total;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final isAr = lang == LitLang.ar;
    final s = stars;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(s == null ? '🎉' : _stars(s), style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              s == null
                  ? (isAr ? 'أنهيت المراجعة!' : 'Review finished!')
                  : s == 3
                      ? (isAr ? 'ممتاز! أنت بطل القراءة 🏆' : 'Excellent! You are a reading star 🏆')
                      : (isAr ? 'أحسنت! كل مرة تتحسّن أكثر 💪' : 'Well done! You get better every time 💪'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            if (total > 0)
              Text(isAr ? 'صحيح من أول مرة: $right من $total' : 'Right the first time: $right of $total',
                  style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                if (onAgain != null)
                  OutlinedButton.icon(onPressed: onAgain, icon: const Icon(Icons.replay), label: Text(isAr ? 'أعد الدرس' : 'Play again')),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _gold, foregroundColor: Colors.black),
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.check_rounded),
                  label: Text(isAr ? 'رجوع للدروس' : 'Back to lessons'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================ parent report
/// The child's reading & writing results on the parent dashboard (child report).
class LiteracyReportCard extends ConsumerStatefulWidget {
  const LiteracyReportCard({super.key, required this.profileId});
  final String profileId;

  @override
  ConsumerState<LiteracyReportCard> createState() => _LiteracyReportCardState();
}

class _LiteracyReportCardState extends ConsumerState<LiteracyReportCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final ar = context.s.isArabic;
    final child = ref.watch(accountProvider).valueOrNull?.profileById(widget.profileId);
    if (child == null || !child.isChild) return const SizedBox.shrink();
    final async = ref.watch(literacyForProvider(widget.profileId));
    final st = async.valueOrNull;
    final tracks = litTracksFor(child);
    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: context.colors.surfaceContainerHighest, borderRadius: BorderRadius.circular(20)),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
        );

    final mistakes = st?.mistakes() ?? const <String>[];
    final shown = _all ? mistakes : mistakes.take(8).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BiText(bi('📖 Reading & writing (Arabic and English)', 'القراءة والكتابة (عربي وإنجليزي)'),
                  style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (async.hasError)
                Text(async.error is AuthFailure && (async.error! as AuthFailure).code == 'unit_not_installed'
                    ? (ar ? 'القسم لم يُفعَّل في قاعدة البيانات بعد.' : 'This section is not installed in the database yet.')
                    : (ar ? 'تعذّر تحميل النتائج.' : 'Could not load the results.'))
              else if (st == null)
                const LinearProgressIndicator()
              else ...[
                if (st.lastActive != null)
                  Text('${ar ? 'آخر نشاط' : 'Last active'}: ${MaterialLocalizations.of(context).formatShortDate(st.lastActive!)}',
                      style: TextStyle(color: context.colors.onSurfaceVariant)),
                for (final t in tracks) ...[
                  const SizedBox(height: 12),
                  Text(t.lang == LitLang.ar ? 'العربية' : 'English',
                      style: TextStyle(fontWeight: FontWeight.w900, color: _langColor(t.lang), fontSize: 16)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: t.lessons.isEmpty ? 0.0 : st.doneIn(t) / t.lessons.length,
                      minHeight: 10,
                      color: _langColor(t.lang),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      pill('📚 ${st.doneIn(t)}/${t.lessons.length} ${ar ? 'درس' : 'lessons'}'),
                      pill('⭐ ${st.starsIn(t)}/${t.lessons.length * 3}'),
                      pill('🔁 ${st.mistakes(t.lang).length} ${ar ? 'للمراجعة' : 'to review'}'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  for (final sk in st.skills(t.lang))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(width: 150, child: Text('${litSkillName(sk.skill, ar)} (${sk.attempts})')),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: sk.accuracy,
                                minHeight: 8,
                                color: sk.accuracy >= 0.8 ? AppTokens.good : (sk.accuracy >= 0.6 ? AppTokens.warn : AppTokens.bad),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${(sk.accuracy * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  if (st.skills(t.lang).isEmpty)
                    Text(ar ? 'لم يبدأ بعد.' : 'Not started yet.', style: TextStyle(color: context.colors.onSurfaceVariant)),
                ],
                const SizedBox(height: 14),
                BiText(bi('Mistakes to review', 'أخطاء تحتاج إلى مراجعة'), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 4),
                if (mistakes.isEmpty)
                  Text(ar ? 'لا توجد أخطاء حاليًا 👍' : 'No open mistakes 👍', style: TextStyle(color: context.colors.onSurfaceVariant)),
                for (final id in shown) _MistakeRow(id: id, stat: st.items[id]!),
                if (mistakes.length > 8)
                  TextButton(
                    onPressed: () => setState(() => _all = !_all),
                    child: Text(_all ? (ar ? 'عرض أقل' : 'Show less') : (ar ? 'عرض الكل (${mistakes.length})' : 'Show all (${mistakes.length})')),
                  ),
                const SizedBox(height: 4),
                Text(
                  ar
                      ? 'الخطأ يختفي من القائمة عندما يجيب ${child.displayName} عليه صحيحًا في «راجع أخطاءك».'
                      : 'A mistake leaves the list when ${child.displayName} gets it right in “Review your mistakes”.',
                  style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MistakeRow extends StatelessWidget {
  const _MistakeRow({required this.id, required this.stat});
  final String id;
  final LitItemStat stat;

  @override
  Widget build(BuildContext context) {
    final ar = context.s.isArabic;
    final hit = litExerciseById(id);
    if (hit == null) return const SizedBox.shrink();
    final lesson = hit.$1;
    final ex = lesson.exercises[hit.$2];
    final lang = lesson.lang;
    final kind = switch (ex.kind) {
      LitKind.listenPick => ar ? 'استماع' : 'Listening',
      LitKind.build => ar ? 'تكوين كلمة' : 'Word building',
      LitKind.dictation => ar ? 'إملاء' : 'Dictation',
      LitKind.speak => ar ? 'نطق' : 'Speaking',
      LitKind.choice => ar ? 'اختيار' : 'Choice',
    };
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: context.colors.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${lesson.emoji} ${lesson.title} · $kind · ${ar ? 'أخطأ' : 'wrong'} ${stat.wrong}/${stat.attempts}',
              style: TextStyle(color: context.colors.onSurfaceVariant, fontSize: 12)),
          if (ex.kind == LitKind.choice && ex.prompt.isNotEmpty)
            Text(ex.prompt, textDirection: _dir(lang), style: const TextStyle(fontSize: 14)),
          Row(
            children: [
              Text(ar ? 'الصحيح: ' : 'Right: ', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.good)),
              Expanded(child: Text(stat.expected.isEmpty ? ex.answer : stat.expected, textDirection: _dir(lang), style: const TextStyle(fontWeight: FontWeight.w800))),
            ],
          ),
          Row(
            children: [
              Text(ar ? 'إجابته: ' : 'Answered: ', style: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.bad)),
              Expanded(child: Text(stat.lastAnswer.isEmpty ? '—' : stat.lastAnswer, textDirection: _dir(lang))),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================ handwriting
/// A lined pad the child writes on with a finger (or a pen / the mouse).
class _HandwritingPad extends StatefulWidget {
  const _HandwritingPad({super.key, required this.lang, required this.enabled, this.height = 240});
  final LitLang lang;
  final bool enabled;
  final double height;

  @override
  State<_HandwritingPad> createState() => _HandwritingPadState();
}

class _HandwritingPadState extends State<_HandwritingPad> {
  final List<List<Offset>> _strokes = [];
  final List<List<int>> _times = [];
  final Stopwatch _clock = Stopwatch()..start();
  Size _size = const Size(320, 240);

  bool get isEmpty => _strokes.every((s) => s.isEmpty);

  void undo() {
    if (_strokes.isNotEmpty) {
      setState(() {
        _strokes.removeLast();
        _times.removeLast();
      });
    }
  }

  void clear() => setState(() {
        _strokes.clear();
        _times.clear();
      });

  void _add(Offset p, {bool start = false}) {
    if (!widget.enabled) return;
    final q = Offset(p.dx.clamp(0, _size.width).toDouble(), p.dy.clamp(0, _size.height).toDouble());
    setState(() {
      final t = _clock.elapsedMilliseconds;
      if (start || _strokes.isEmpty) {
        _strokes.add([q]);
        _times.add([t]);
      } else {
        _strokes.last.add(q);
        _times.last.add(t);
      }
    });
  }

  /// The writing as pen strokes (x, y, time) for the handwriting reader.
  HwInk toInk() => HwInk([
        for (var i = 0; i < _strokes.length; i++)
          if (_strokes[i].isNotEmpty)
            HwStroke([for (final p in _strokes[i]) p.dx.round()], [for (final p in _strokes[i]) p.dy.round()],
                List<int>.of(_times[i])),
      ], _size.width.round(), _size.height.round());

  @override
  Widget build(BuildContext context) {
    final isAr = widget.lang == LitLang.ar;
    final ink = Theme.of(context).colorScheme.onSurface;
    return LayoutBuilder(builder: (context, box) {
      final h = widget.height;
      _size = Size(box.maxWidth, h);
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            border: Border.all(color: _langColor(widget.lang), width: 2),
            borderRadius: BorderRadius.circular(18),
          ),
          // The empty drag callbacks win the gesture so the page does not scroll while writing.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (_) {},
            onHorizontalDragUpdate: (_) {},
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _add(e.localPosition, start: true),
              onPointerMove: (e) => _add(e.localPosition),
              child: CustomPaint(
                size: Size(box.maxWidth, h),
                painter: _InkPainter(_strokes, ink, hint: isEmpty ? (isAr ? '✍️ اكتب هنا بإصبعك' : '✍️ Write here with your finger') : null),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.strokes, this.ink, {this.hint});
  final List<List<Offset>> strokes;
  final Color ink;
  final String? hint;

  static void paintStrokes(Canvas c, List<List<Offset>> strokes, Color color, double width) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.length == 1) {
        c.drawCircle(s.first, width / 2, Paint()..color = color);
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length; i++) {
        path.lineTo(s[i].dx, s[i].dy);
      }
      c.drawPath(path, p);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = ink.withValues(alpha: 0.12)
      ..strokeWidth = 1.5;
    for (final f in [0.38, 0.66]) {
      canvas.drawLine(Offset(16, size.height * f), Offset(size.width - 16, size.height * f), line);
    }
    if (hint != null) {
      final tp = TextPainter(
        text: TextSpan(text: hint, style: TextStyle(color: ink.withValues(alpha: 0.35), fontSize: 18)),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: size.width - 32);
      tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
    }
    paintStrokes(canvas, strokes, ink, 5);
  }

  @override
  bool shouldRepaint(covariant _InkPainter old) => true;
}

/// What the child wrote (wrong / extra letters in red) and the right answer
/// (the letters to fix in green). Arabic letters stay joined across colours.
class _LetterDiffView extends StatelessWidget {
  const _LetterDiffView({required this.written, required this.answer, required this.lang, required this.right, required this.byHand});
  final String written;
  final String answer;
  final LitLang lang;
  final bool right;
  final bool byHand;

  static const _zwj = '\u200D';

  TextSpan _spans(List<(String, LitMark)> letters, Color base, Color mark, {bool underline = false}) {
    final isAr = lang == LitLang.ar;
    final out = <TextSpan>[];
    for (var i = 0; i < letters.length; i++) {
      final (ch, m) = letters[i];
      final hot = m != LitMark.ok;
      // keep Arabic letters joined where the colour changes
      final prev = i > 0 ? letters[i - 1].$1 : ' ';
      final next = i + 1 < letters.length ? letters[i + 1].$1 : ' ';
      final joinL = isAr && prev != ' ' && ch != ' ' && (letters[i - 1].$2 != LitMark.ok) != hot;
      final joinR = isAr && next != ' ' && ch != ' ' && (letters[i + 1].$2 != LitMark.ok) != hot;
      out.add(TextSpan(
        text: '${joinL ? _zwj : ''}$ch${joinR ? _zwj : ''}',
        style: TextStyle(
          color: hot ? mark : base,
          backgroundColor: hot ? mark.withValues(alpha: 0.12) : null,
          decoration: hot && underline ? TextDecoration.underline : null,
          decorationColor: mark,
          decorationThickness: 2,
        ),
      ));
    }
    return TextSpan(children: out);
  }

  @override
  Widget build(BuildContext context) {
    final isAr = lang == LitLang.ar;
    final diff = litLetterDiff(written, answer, lang);
    final ink = Theme.of(context).colorScheme.onSurface;
    const big = TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.6);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: (right ? _good : _bad).withValues(alpha: 0.5), width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(byHand ? (isAr ? 'ما كتبتَه بيدك:' : 'What you wrote:') : (isAr ? 'ما كتبتَه:' : 'What you typed:'),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          Text.rich(
            written.trim().isEmpty ? TextSpan(text: '—', style: TextStyle(color: ink)) : _spans(diff.written, ink, _bad),
            style: big,
            textDirection: _dir(lang),
            textAlign: TextAlign.center,
          ),
          if (!right) ...[
            const Divider(),
            Text(isAr ? 'الكتابة الصحيحة (الحروف المطلوب تصحيحها بالأخضر):' : 'The right spelling (letters to fix in green):',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Text.rich(_spans(diff.correct, ink, _good, underline: true), style: big, textDirection: _dir(lang), textAlign: TextAlign.center),
          ],
        ],
      ),
    );
  }
}
