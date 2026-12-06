import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/options.dart';
import '../theme.dart';
import '../widgets/math_text.dart';
import 'staff_ui.dart';

/// Shows one bank question in full, with its approved answer and worked
/// solution. [onToggle] adds or removes it from the quiz being built.
Future<void> showQuestionPreview(
  BuildContext context, {
  required String questionId,
  bool? inQuiz,
  VoidCallback? onToggle,
}) => showDialog(
  context: context,
  builder: (_) => _PreviewDialog(
    questionId: questionId,
    inQuiz: inQuiz,
    onToggle: onToggle,
  ),
);

class _PreviewDialog extends StatefulWidget {
  final String questionId;
  final bool? inQuiz;
  final VoidCallback? onToggle;

  const _PreviewDialog({required this.questionId, this.inQuiz, this.onToggle});

  @override
  State<_PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<_PreviewDialog> {
  late final Future<Map<String, dynamic>> _q = AceApi.instance.bankQuestion(
    widget.questionId,
  );
  bool _showKey = false;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: FutureBuilder<Map<String, dynamic>>(
          future: _q,
          builder: (context, snap) {
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.all(28),
                child: Text(AceApi.message(snap.error!)),
              );
            }
            if (!snap.hasData) {
              return const SizedBox(
                height: 240,
                child: Center(
                  child: CircularProgressIndicator(color: Ace.amber),
                ),
              );
            }
            return _body(snap.data!);
          },
        ),
      ),
    );
  }

  Widget _body(Map<String, dynamic> q) {
    final topic = q['topic'] as Map?;
    final key = q['key'] as Map?;
    final steps = (key?['worked_solution'] as List?) ?? const [];
    final choices = parseChoices(q['options']);
    final parts = [
      for (final p in (q['parts'] as List? ?? const []))
        if ((p as Map)['prompt_markdown'] != null) p,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (topic != null)
                      Tag('${topic['ref']} ${topic['title']}', color: Ace.navy),
                    Tag(
                      kindLabel(q['kind'] as String?),
                      icon: kindIcon(q['kind'] as String?),
                    ),
                    Tag('${q['max_marks']} marks', color: Ace.warn),
                    if (q['difficulty'] != null) Tag('${q['difficulty']}'),
                    if (q['review_status'] != 'published')
                      Tag(
                        '${q['review_status']}'.replaceAll('_', ' '),
                        color: Ace.bad,
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Ace.line),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
            children: [
              MathText(
                q['prompt_markdown'] as String? ?? '',
                style: const TextStyle(fontSize: 17, height: 1.55),
              ),
              for (final p in parts) ...[
                const SizedBox(height: 10),
                MathText(
                  '(${p['label']}) ${p['prompt_markdown']}'
                  '${p['marks'] == null ? '' : '  [${p['marks']}]'}',
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
              ],
              if (choices.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final c in choices)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _showKey && key?['correct_option'] == c.label
                          ? Ace.goodSoft
                          : Ace.paper,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Text(
                          c.label,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: MathText(c.text)),
                      ],
                    ),
                  ),
              ],
              if (q['answer_unit'] != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Answer in ${q['answer_unit']}',
                  style: const TextStyle(color: Ace.inkSoft),
                ),
              ],
              const SizedBox(height: 18),
              if (key == null)
                const Text(
                  'No marking guide on file for this question.',
                  style: TextStyle(color: Ace.inkSoft),
                )
              else if (!_showKey)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _showKey = true),
                    icon: const Icon(Icons.visibility_rounded, size: 18),
                    label: const Text('Show answer and worked solution'),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Ace.goodSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (key['answer'] != null)
                        MathText(
                          'Answer: ${key['answer']}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        )
                      else if (key['value'] != null)
                        Text(
                          'Answer: ${key['value']} ${key['unit'] ?? ''}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      if (steps.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Worked solution',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        for (final (i, s) in steps.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: MathText('${i + 1}. $s'),
                          ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                [
                  if (q['lesson'] != null) 'From the lesson "${q['lesson']}"',
                  if (q['is_past_paper'] == true) 'Past-paper question',
                  'ID ${q['id']}',
                ].join(' · '),
                style: const TextStyle(color: Ace.inkSoft, fontSize: 12.5),
              ),
            ],
          ),
        ),
        if (widget.onToggle != null) ...[
          const Divider(height: 1, color: Ace.line),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Align(
              alignment: Alignment.centerRight,
              child: widget.inQuiz == true
                  ? OutlinedButton.icon(
                      onPressed: () {
                        widget.onToggle!();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.remove_rounded, size: 18),
                      label: const Text('Remove from quiz'),
                    )
                  : FilledButton.icon(
                      onPressed: () {
                        widget.onToggle!();
                        Navigator.pop(context);
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add to quiz'),
                    ),
            ),
          ),
        ],
      ],
    );
  }
}
