import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/widgets/account_widgets.dart';
import '../../domain/models.dart';
import '../../state/session.dart';
import 'sheets_view_stub.dart' if (dart.library.js_interop) 'sheets_view_web.dart' as view;

// "شيتات التمارين": 40 maths stages per grade (10 each of - + x ÷) and Arabic
// sheets, with show / hide answers. The page itself is web/sheets/index.html.

const sheetsRoute = '/sheets';

/// Which grade's sheets a profile sees: '3', '6', or 'all' for the parent.
String sheetsGradeFor(LearnerProfile? p) {
  if (p == null || !p.isChild) return 'all';
  final g = p.grade;
  if (g == null) return 'all';
  return g <= 4 ? '3' : '6';
}

class SheetsScreen extends ConsumerWidget {
  const SheetsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = sheetsGradeFor(ref.watch(currentProfileProvider));
    return AccountScaffold(
      title: context.s.isArabic ? 'تمارين الحساب والعربي' : 'Math & Arabic practice sheets',
      body: view.buildSheetsView('sheets/index.html?g=$g&v=1'),
    );
  }
}

/// Card on the home screen.
class SheetsHomeCard extends StatelessWidget {
  const SheetsHomeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = context.s.isArabic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => context.push(sheetsRoute),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFF7A2BBF), Color(0xFF0B5CC4)]),
          ),
          child: Row(
            children: [
              const Text('📝', style: TextStyle(fontSize: 42)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ar ? 'شيتات التمارين' : 'Practice sheets',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                    Text(ar ? '40 مرحلة حساب وتمارين عربي، والإجابات بضغطة' : '40 math stages and Arabic, answers on tap',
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
