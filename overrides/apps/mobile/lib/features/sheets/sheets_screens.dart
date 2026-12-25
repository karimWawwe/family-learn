import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/widgets/account_widgets.dart';
import '../../domain/models.dart';
import '../../state/session.dart';
import 'sheets_view_stub.dart' if (dart.library.js_interop) 'sheets_view_web.dart' as view;

// Practice sheets with show / hide answers. The Arabic sheets sit with the Arabic
// lessons and the maths sheets (10 stages each of - + x ÷) with the maths games.
// The page itself is web/sheets/index.html (s=ar | s=math).

const arabicSheetsRoute = '/sheets/arabic';
const mathSheetsRoute = '/sheets/math';

enum SheetsSubject { arabic, math }

/// Which grade's sheets a profile sees: '3', '6', or 'all' for the parent.
String sheetsGradeFor(LearnerProfile? p) {
  if (p == null || !p.isChild) return 'all';
  final g = p.grade;
  if (g == null) return 'all';
  return g <= 4 ? '3' : '6';
}

class SheetsScreen extends ConsumerWidget {
  const SheetsScreen({super.key, required this.subject});

  final SheetsSubject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = sheetsGradeFor(ref.watch(currentProfileProvider));
    return AccountScaffold(
      title: _sheetsTitle(subject, context.s.isArabic),
      body: view.buildSheetsView('sheets/index.html?s=${subject == SheetsSubject.arabic ? 'ar' : 'math'}&g=$g&v=3'),
    );
  }
}

String _sheetsTitle(SheetsSubject s, bool ar) => s == SheetsSubject.arabic
    ? (ar ? 'شيتات العربي' : 'Arabic sheets')
    : (ar ? 'شيتات الماث' : 'Math sheets');

/// Entry card: Arabic sheets or maths sheets.
class SheetsCard extends StatelessWidget {
  const SheetsCard({super.key, required this.subject, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 12)});

  final SheetsSubject subject;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final ar = context.s.isArabic;
    final arabic = subject == SheetsSubject.arabic;
    return Padding(
      padding: padding,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => context.push(arabic ? arabicSheetsRoute : mathSheetsRoute),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(
              colors: arabic
                  ? const [Color(0xFF0B6E4F), Color(0xFF00707C)]
                  : const [Color(0xFF7A2BBF), Color(0xFF0B5CC4)],
            ),
          ),
          child: Row(
            children: [
              Text(arabic ? '📝' : '🧮', style: const TextStyle(fontSize: 42)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_sheetsTitle(subject, ar),
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    Text(
                        arabic
                            ? (ar ? 'تمارين عربي، والإجابات بضغطة' : 'Arabic exercises, answers on tap')
                            : (ar ? '40 مرحلة: − + × ÷ والإجابات بضغطة' : '40 stages: − + × ÷, answers on tap'),
                        style: const TextStyle(color: Colors.white)),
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
