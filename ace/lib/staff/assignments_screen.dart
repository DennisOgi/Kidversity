import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/when.dart';
import '../theme.dart';
import 'assign_dialog.dart';
import 'classes.dart';
import 'staff_ui.dart';

/// Set work and follow it: assignments, the quizzes they come from, and the
/// classes they go to.
class AssignmentsScreen extends StatelessWidget {
  final String tab;

  const AssignmentsScreen({super.key, this.tab = 'assignments'});

  @override
  Widget build(BuildContext context) {
    final current = switch (tab) {
      'quizzes' || 'classes' => tab,
      _ => 'assignments',
    };
    return StaffShell(
      current: '/staff/assignments',
      title: 'Assignments',
      subtitle:
          'Build quizzes from the question bank and set them as timed '
          'or take-home work.',
      actions: [
        FilledButton.icon(
          onPressed: () => context.go('/staff/quizzes/new'),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('New quiz'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: 'assignments',
                  icon: Icon(Icons.assignment_rounded, size: 18),
                  label: Text('Set work', softWrap: false),
                ),
                ButtonSegment(
                  value: 'quizzes',
                  icon: Icon(Icons.quiz_rounded, size: 18),
                  label: Text('Quizzes', softWrap: false),
                ),
                ButtonSegment(
                  value: 'classes',
                  icon: Icon(Icons.groups_rounded, size: 18),
                  label: Text('Classes', softWrap: false),
                ),
              ],
              selected: {current},
              onSelectionChanged: (s) => context.go(
                s.first == 'assignments'
                    ? '/staff/assignments'
                    : '/staff/assignments?tab=${s.first}',
              ),
            ),
          ),
          const SizedBox(height: 20),
          switch (current) {
            'quizzes' => const _QuizzesTab(),
            'classes' => const ClassesTab(),
            _ => const _AssignmentsTab(),
          },
        ],
      ),
    );
  }
}

// Assignments ------------------------------------------------------------------

class _AssignmentsTab extends StatefulWidget {
  const _AssignmentsTab();

  @override
  State<_AssignmentsTab> createState() => _AssignmentsTabState();
}

class _AssignmentsTabState extends State<_AssignmentsTab> {
  late Future<List<Map<String, dynamic>>> _list = AceApi.instance.assignments();
  bool _mine = false;

  void _reload() => setState(() => _list = AceApi.instance.assignments());

  @override
  Widget build(BuildContext context) {
    return StaffAsync<List<Map<String, dynamic>>>(
      future: _list,
      onRetry: _reload,
      builder: (all) {
        if (all.isEmpty) return const _NoAssignments();
        final shown = [
          for (final a in all)
            if (!_mine || a['is_mine'] == true) a,
        ];
        List<Map<String, dynamic>> inState(String s) => [
          for (final a in shown)
            if (a['state'] == s) a,
        ];
        final groups = [
          ('Open now', inState('open')),
          ('Scheduled', inState('scheduled')),
          ('Closed', inState('closed')),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                FilterChip(
                  label: const Text('Set by me'),
                  selected: _mine,
                  onSelected: (v) => setState(() => _mine = v),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Panel(
                  child: Text(
                    'You have not set any work yet.',
                    style: TextStyle(color: Ace.inkSoft),
                  ),
                ),
              ),
            for (final (label, items) in groups)
              if (items.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
                  child: Text(
                    '$label · ${items.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: Ace.inkSoft,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                for (final a in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AssignmentRow(data: a),
                  ),
              ],
          ],
        );
      },
    );
  }
}

class _NoAssignments extends StatelessWidget {
  const _NoAssignments();

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String title, String body) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: Ace.amberSoft,
            child: Text(
              '$n',
              style: const TextStyle(
                color: Ace.warn,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(body, style: const TextStyle(color: Ace.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
    return Panel(
      title: 'Set your first assignment',
      subtitle: 'Three steps, a couple of minutes.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          step(
            1,
            'Make a class',
            'Group the students you teach, under Classes.',
          ),
          step(
            2,
            'Build a quiz',
            'Tick the topics the class has covered and add questions from '
                'the bank.',
          ),
          step(
            3,
            'Assign it',
            'Choose when it opens, when it is due, and whether it is timed. '
                'Students see it on their home page.',
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: () => context.go('/staff/quizzes/new'),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Build a quiz'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/staff/assignments?tab=classes'),
                icon: const Icon(Icons.groups_rounded, size: 18),
                label: const Text('Set up classes'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// When an assignment opens or is due, in words.
String assignmentTiming(Map<String, dynamic> a) {
  final opens = parseTime(a['opens_at']);
  final due = parseTime(a['due_at']);
  final now = DateTime.now();
  if (a['state'] == 'closed') {
    return due == null ? 'Closed' : 'Was due ${when(due)}';
  }
  if (opens != null && opens.isAfter(now)) {
    return 'Opens ${when(opens)}'
        '${due == null ? '' : ' · due ${when(due)}'}';
  }
  if (due == null) return 'No due date';
  if (due.isBefore(now)) return 'Was due ${when(due)} · late work allowed';
  return 'Due ${when(due)} (${relative(due)})';
}

class _AssignmentRow extends StatelessWidget {
  final Map<String, dynamic> data;

  const _AssignmentRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final subject = data['subject'] as String? ?? '';
    final assigned = (data['assigned'] as num?)?.toInt() ?? 0;
    final submitted = (data['submitted'] as num?)?.toInt() ?? 0;
    final started = (data['started'] as num?)?.toInt() ?? 0;
    final toMark = (data['to_mark'] as num?)?.toInt() ?? 0;
    final average = data['average'] as num?;
    final limit = (data['time_limit'] as num?)?.toInt();
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final progress = SizedBox(
      width: wide ? 170 : double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$submitted of $assigned handed in',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: assigned == 0 ? 0 : submitted / assigned,
              backgroundColor: const Color(0xFFEDEFF5),
              color: Ace.good,
            ),
          ),
          if (started > submitted) ...[
            const SizedBox(height: 4),
            Text(
              '${started - submitted} working on it now',
              style: const TextStyle(color: Ace.inkSoft, fontSize: 12),
            ),
          ],
        ],
      ),
    );

    final tags = Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        if (toMark > 0)
          Tag(
            '$toMark to mark',
            icon: Icons.rate_review_rounded,
            color: Ace.warn,
          ),
        if (average != null)
          Tag('Average ${average.round()}%', color: Ace.navy),
        if (limit != null) Tag(minutes(limit), icon: Icons.timer_outlined),
        if (data['released'] == true)
          const Tag(
            'Results out',
            icon: Icons.visibility_rounded,
            color: Ace.good,
          )
        else if (data['results_release'] == 'manual')
          const Tag('Results held', icon: Icons.visibility_off_rounded),
      ],
    );

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/staff/assignments/${data['id']}'),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE4E8F1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Ace.subjectSoft(subject),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.assignment_rounded,
                      color: Ace.subject(subject),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data['title'] as String? ?? '',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            '${data['stage']} $subject',
                            if (data['class'] != null) '${data['class']}',
                            '${data['questions']} questions',
                            '${marks(data['max_marks'])} marks',
                          ].join(' · '),
                          style: const TextStyle(
                            color: Ace.inkSoft,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          assignmentTiming(data),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        tags,
                      ],
                    ),
                  ),
                  if (wide) ...[const SizedBox(width: 16), progress],
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right_rounded, color: Ace.inkSoft),
                ],
              ),
              if (!wide) ...[const SizedBox(height: 12), progress],
            ],
          ),
        ),
      ),
    );
  }
}

// Quizzes ----------------------------------------------------------------------

class _QuizzesTab extends StatefulWidget {
  const _QuizzesTab();

  @override
  State<_QuizzesTab> createState() => _QuizzesTabState();
}

class _QuizzesTabState extends State<_QuizzesTab> {
  late Future<List<Map<String, dynamic>>> _list = AceApi.instance.quizzes();

  void _reload() => setState(() => _list = AceApi.instance.quizzes());

  Future<void> _assign(Map<String, dynamic> q) async {
    final id = await showAssignDialog(
      context,
      quizId: q['id'] as String,
      quizTitle: q['title'] as String? ?? '',
      questionCount: (q['questions'] as num?)?.toInt() ?? 0,
      maxMarks: (q['max_marks'] as num?)?.toInt() ?? 0,
    );
    if (id != null && mounted) {
      showMessage(context, 'Assigned. Students can see it on their home page.');
      context.go('/staff/assignments/$id');
    }
  }

  Future<void> _delete(Map<String, dynamic> q) async {
    final used = ((q['assigned'] as num?)?.toInt() ?? 0) > 0;
    final ok = await confirmAction(
      context,
      title: 'Delete "${q['title']}"?',
      body: used
          ? 'The quiz leaves your list. Assignments already set from it carry '
                'on unchanged, with all their results.'
          : 'The quiz is deleted. Its questions stay in the bank.',
      action: 'Delete quiz',
      danger: true,
    );
    if (!ok) return;
    try {
      await AceApi.instance.deleteQuiz(q['id'] as String);
      _reload();
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StaffAsync<List<Map<String, dynamic>>>(
      future: _list,
      onRetry: _reload,
      builder: (quizzes) {
        if (quizzes.isEmpty) {
          return Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'No quizzes yet. A quiz is a set of bank questions you can '
                  'assign as many times as you like, to different classes.',
                  style: TextStyle(color: Ace.inkSoft),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => context.go('/staff/quizzes/new'),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Build a quiz'),
                ),
              ],
            ),
          );
        }
        return TileGrid(
          minWidth: 300,
          children: [
            for (final q in quizzes)
              _QuizCard(
                data: q,
                onAssign: () => _assign(q),
                onDelete: () => _delete(q),
              ),
          ],
        );
      },
    );
  }
}

class _QuizCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onAssign;
  final VoidCallback onDelete;

  const _QuizCard({
    required this.data,
    required this.onAssign,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final subject = data['subject'] as String? ?? '';
    final assigned = (data['assigned'] as num?)?.toInt() ?? 0;
    void edit() => context.go('/staff/quizzes/${data['id']}');
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Tag(
                      '${data['stage']} $subject',
                      color: Ace.subject(subject),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      data['title'] as String? ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Quiz actions',
                onSelected: (v) => v == 'edit' ? edit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit quiz')),
                  PopupMenuItem(value: 'delete', child: Text('Delete quiz')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${data['questions']} questions · ${marks(data['max_marks'])} marks',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          Text(
            [
              assigned == 0
                  ? 'Not assigned yet'
                  : 'Assigned $assigned time${assigned == 1 ? '' : 's'}',
              if (data['is_mine'] != true && data['author'] != null)
                'by ${data['author']}',
              'edited ${timeAgo(data['updated_at'])}',
            ].join(' · '),
            style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onPressed: onAssign,
                icon: const Icon(Icons.send_rounded, size: 16),
                label: const Text('Assign'),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: edit,
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Edit'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
