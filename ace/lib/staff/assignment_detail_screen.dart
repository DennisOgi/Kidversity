import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/options.dart';
import '../data/when.dart';
import '../theme.dart';
import '../widgets/math_text.dart';
import 'assign_dialog.dart';
import 'staff_ui.dart';

/// One assignment: its settings, who has handed in, a student × question
/// results grid (each cell opens the attempt for marking), and how each
/// question went.
class AssignmentDetailScreen extends StatefulWidget {
  final String assignmentId;

  const AssignmentDetailScreen({super.key, required this.assignmentId});

  @override
  State<AssignmentDetailScreen> createState() => _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState extends State<AssignmentDetailScreen> {
  Map<String, dynamic>? _data;
  Object? _error;
  bool _busy = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    // Keep the grid live while students are working.
    _poll = Timer.periodic(const Duration(seconds: 45), (_) {
      if (_overall(_data) == 'open' && !_busy) _load();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await AceApi.instance.assignmentDetail(widget.assignmentId);
      if (mounted) {
        setState(() {
          _data = d;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _update(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
      StaffSession.refresh();
      if (done != null && mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _id => widget.assignmentId;

  Future<void> _changeDue() async {
    final d = _data!;
    final current = parseTime(d['due_at']);
    final picked = await pickDateTime(
      context,
      current ?? DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    await _update(
      () => AceApi.instance.updateAssignment(_id, dueAt: picked),
      done: 'Due ${when(picked)}.',
    );
  }

  Future<void> _release() async {
    final ok = await confirmAction(
      context,
      title: 'Release results now?',
      body:
          'Students who have handed in will see their marks, the answers and '
          'the worked solutions. Anyone who hands in later sees theirs '
          'straight away. Work still to mark shows as "being marked".',
      action: 'Release results',
    );
    if (!ok) return;
    await _update(
      () => AceApi.instance.updateAssignment(_id, releaseNow: true),
      done: 'Results released.',
    );
  }

  Future<void> _close() async {
    final ok = await confirmAction(
      context,
      title: 'Close this assignment?',
      body:
          'No one can start or carry on. Anyone still working is handed in '
          'with the answers they had saved. You can reopen it later.',
      action: 'Close now',
      danger: true,
    );
    if (!ok) return;
    await _update(
      () => AceApi.instance.updateAssignment(_id, closeNow: true),
      done: 'Closed.',
    );
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Delete this assignment?',
      body:
          'No student has started it yet. It disappears from their home '
          'pages. The quiz itself is kept.',
      action: 'Delete',
      danger: true,
    );
    if (!ok) return;
    try {
      await AceApi.instance.deleteAssignment(_id);
      if (mounted) context.go('/staff/assignments');
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
  }

  Future<void> _addStudents() async {
    final already = {
      for (final s in (_data!['students'] as List? ?? const []))
        (s as Map)['user_id'] as String,
    };
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AddStudentsDialog(exclude: already),
    );
    if (picked == null || picked.isEmpty) return;
    await _update(
      () => AceApi.instance.updateAssignment(_id, addStudents: picked),
      done: 'Added ${picked.length} student${picked.length == 1 ? '' : 's'}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return StaffShell(
        current: '/staff/assignments',
        title: 'Assignment',
        child: _error != null
            ? Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AceApi.message(_error!)),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              )
            : const Padding(
                padding: EdgeInsets.all(60),
                child: Center(
                  child: CircularProgressIndicator(color: Ace.amber),
                ),
              ),
      );
    }

    final state = _overall(d);
    final students = [
      for (final s in (d['students'] as List? ?? const []))
        Map<String, dynamic>.from(s as Map),
    ];
    final questions = [
      for (final q in (d['questions'] as List? ?? const []))
        Map<String, dynamic>.from(q as Map),
    ];
    final anyStarted = students.any((s) => s['started_at'] != null);
    final released = d['released'] == true;
    final submitted = students.where((s) => s['submitted_at'] != null).length;

    return StaffShell(
      current: '/staff/assignments',
      title: d['title'] as String? ?? 'Assignment',
      subtitle: [
        '${d['stage']} ${d['subject']}',
        if (d['class'] != null) '${(d['class'] as Map)['name']}',
        if (d['author'] != null) 'set by ${d['author']}',
      ].join(' · '),
      actions: [
        OutlinedButton.icon(
          onPressed: () => context.go('/staff/assignments'),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
          label: const Text('All assignments'),
        ),
        if (!released && submitted > 0)
          FilledButton.icon(
            onPressed: _busy ? null : _release,
            icon: const Icon(Icons.visibility_rounded, size: 18),
            label: const Text('Release results'),
          ),
        PopupMenuButton<String>(
          tooltip: 'More actions',
          enabled: !_busy,
          onSelected: (v) => switch (v) {
            'due' => _changeDue(),
            'clear_due' => _update(
              () => AceApi.instance.updateAssignment(_id, clearDue: true),
              done: 'Due date removed.',
            ),
            'late_on' => _update(
              () => AceApi.instance.updateAssignment(_id, allowLate: true),
              done: 'Late work is now accepted.',
            ),
            'late_off' => _update(
              () => AceApi.instance.updateAssignment(_id, allowLate: false),
              done: 'Late work is no longer accepted.',
            ),
            'add' => _addStudents(),
            'close' => _close(),
            'reopen' => _update(
              () => AceApi.instance.updateAssignment(_id, reopen: true),
              done: 'Reopened.',
            ),
            'quiz' => context.go('/staff/quizzes/${d['quiz_id']}'),
            'delete' => _delete(),
            _ => null,
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'due',
              child: Text(
                d['due_at'] == null ? 'Set a due time' : 'Change due time',
              ),
            ),
            if (d['due_at'] != null && d['results_release'] != 'after_due')
              const PopupMenuItem(
                value: 'clear_due',
                child: Text('Remove due time'),
              ),
            if (d['allow_late'] == true)
              const PopupMenuItem(
                value: 'late_off',
                child: Text('Stop accepting late work'),
              )
            else
              const PopupMenuItem(
                value: 'late_on',
                child: Text('Accept late work'),
              ),
            const PopupMenuItem(value: 'add', child: Text('Add students')),
            if (d['quiz_id'] != null)
              const PopupMenuItem(value: 'quiz', child: Text('Open the quiz')),
            const PopupMenuDivider(),
            if (d['closed_at'] != null)
              const PopupMenuItem(value: 'reopen', child: Text('Reopen'))
            else
              const PopupMenuItem(value: 'close', child: Text('Close now')),
            if (!anyStarted)
              const PopupMenuItem(
                value: 'delete',
                child: Text('Delete', style: TextStyle(color: Ace.bad)),
              ),
          ],
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Ace.line, width: 1.5),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Manage',
                  style: TextStyle(
                    color: Ace.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 4),
                Icon(Icons.expand_more_rounded, color: Ace.navy, size: 20),
              ],
            ),
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_busy) const LinearProgressIndicator(color: Ace.amber),
          _SettingsStrip(data: d, state: state),
          const SizedBox(height: 16),
          _Kpis(students: students, data: d),
          const SizedBox(height: 16),
          _ResultsGrid(
            students: students,
            questions: questions,
            onRefresh: _load,
          ),
          const SizedBox(height: 16),
          _QuestionBreakdown(questions: questions, submitted: submitted),
        ],
      ),
    );
  }
}

/// open, scheduled or closed: the same rules as the assignments list.
String _overall(Map<String, dynamic>? d) {
  if (d == null) return 'open';
  final now = parseTime(d['server_now']) ?? DateTime.now();
  final closed = parseTime(d['closed_at']);
  if (closed != null && !closed.isAfter(now)) return 'closed';
  final opens = parseTime(d['opens_at']);
  if (opens != null && opens.isAfter(now)) return 'scheduled';
  final due = parseTime(d['due_at']);
  final working = (d['students'] as List? ?? const []).any(
    (s) => (s as Map)['state'] == 'in_progress',
  );
  if (due != null && due.isBefore(now) && d['allow_late'] != true && !working) {
    return 'closed';
  }
  return 'open';
}

String releaseWords(String? mode) => switch (mode) {
  'after_due' => 'After the due time',
  'manual' => 'When you release them',
  _ => 'As soon as each student hands in',
};

class _SettingsStrip extends StatelessWidget {
  final Map<String, dynamic> data;
  final String state;

  const _SettingsStrip({required this.data, required this.state});

  @override
  Widget build(BuildContext context) {
    final opens = parseTime(data['opens_at']);
    final due = parseTime(data['due_at']);
    final limit = (data['time_limit'] as num?)?.toInt();
    final (stateLabel, stateColor) = switch (state) {
      'scheduled' => ('Scheduled', Ace.maths),
      'closed' => ('Closed', Ace.inkSoft),
      _ => ('Open', Ace.good),
    };
    Widget item(IconData icon, String label, String value, {Color? color}) =>
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 150),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: color ?? Ace.inkSoft),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(color: Ace.inkSoft, fontSize: 12),
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: color ?? Ace.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 28,
            runSpacing: 14,
            children: [
              item(Icons.circle, 'Status', stateLabel, color: stateColor),
              item(
                Icons.play_circle_outline_rounded,
                'Opens',
                opens == null ? '—' : when(opens),
              ),
              item(
                Icons.event_rounded,
                'Due',
                due == null
                    ? 'No due time'
                    : '${when(due)}${data['allow_late'] == true ? ' · late OK' : ''}',
              ),
              item(
                Icons.timer_outlined,
                'Time limit',
                limit == null ? 'Untimed' : minutes(limit),
              ),
              item(
                Icons.calculate_outlined,
                'Calculator',
                data['allow_calculator'] == true ? 'Allowed' : 'Not allowed',
              ),
              item(
                data['released'] == true
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                'Results',
                data['released'] == true
                    ? 'Released'
                    : releaseWords(data['results_release'] as String?),
                color: data['released'] == true ? Ace.good : null,
              ),
              if (data['shuffle'] == true)
                item(Icons.shuffle_rounded, 'Order', 'Shuffled per student'),
            ],
          ),
          if ((data['instructions'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: Ace.line),
            const SizedBox(height: 12),
            Text(
              data['instructions'] as String,
              style: const TextStyle(color: Ace.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

class _Kpis extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  final Map<String, dynamic> data;

  const _Kpis({required this.students, required this.data});

  @override
  Widget build(BuildContext context) {
    final total = students.length;
    final handed = students.where((s) => s['submitted_at'] != null).toList();
    final working = students.where((s) => s['state'] == 'in_progress').length;
    final late = handed.where((s) => s['late'] == true).length;
    var toMark = 0;
    final percents = <double>[];
    for (final s in handed) {
      final score = s['score'] as Map?;
      if (score == null) continue;
      final pending = (score['pending'] as num?)?.toInt() ?? 0;
      toMark += pending;
      final max = (score['max'] as num?)?.toDouble() ?? 0;
      if (pending == 0 && max > 0) {
        percents.add(100 * ((score['awarded'] as num?)?.toDouble() ?? 0) / max);
      }
    }
    final average = percents.isEmpty
        ? null
        : percents.reduce((a, b) => a + b) / percents.length;
    final missed = students.where((s) => s['state'] == 'missed').length;
    return TileGrid(
      minWidth: 200,
      children: [
        Kpi(
          icon: Icons.task_alt_rounded,
          color: Ace.good,
          label: 'Handed in',
          value: '${handed.length}/$total',
          caption: [
            if (late > 0) '$late late',
            if (missed > 0) '$missed missed',
            if (late == 0 && missed == 0) 'of the students assigned',
          ].join(' · '),
        ),
        Kpi(
          icon: Icons.edit_rounded,
          color: Ace.maths,
          label: 'Working now',
          value: '$working',
          caption: 'Started, not yet handed in',
        ),
        Kpi(
          icon: Icons.rate_review_rounded,
          color: Ace.warn,
          label: 'Answers to mark',
          value: '$toMark',
          caption: toMark == 0 ? 'All caught up' : 'Open the marking queue',
          highlight: toMark > 0,
          onTap: toMark == 0 ? null : () => context.go('/staff/marking'),
        ),
        Kpi(
          icon: Icons.insights_rounded,
          color: Ace.navy,
          label: 'Average score',
          value: average == null ? '—' : '${average.round()}%',
          caption: percents.isEmpty
              ? 'Shows once work is fully marked'
              : 'Across ${percents.length} fully marked',
        ),
      ],
    );
  }
}

/// Where a student is, in words, with a colour.
(String, Color) studentStateLook(String? state, {bool late = false}) =>
    switch (state) {
      'submitted' => (late ? 'Handed in late' : 'Handed in', Ace.good),
      'in_progress' => ('Working', Ace.maths),
      'time_up' => ('Time up', Ace.warn),
      'upcoming' => ('Not open yet', Ace.inkSoft),
      'missed' => ('Missed', Ace.bad),
      'late' => ('Overdue', Ace.warn),
      _ => ('Not started', Ace.inkSoft),
    };

class _ResultsGrid extends StatelessWidget {
  final List<Map<String, dynamic>> students;
  final List<Map<String, dynamic>> questions;
  final VoidCallback onRefresh;

  const _ResultsGrid({
    required this.students,
    required this.questions,
    required this.onRefresh,
  });

  static const _nameW = 210.0;
  static const _stateW = 130.0;
  static const _scoreW = 92.0;
  static const _cellW = 50.0;

  @override
  Widget build(BuildContext context) {
    final header = Row(
      children: [
        const SizedBox(width: _nameW, child: _Head('Student')),
        const SizedBox(width: _stateW, child: _Head('Status')),
        const SizedBox(width: _scoreW, child: _Head('Score')),
        for (final q in questions)
          SizedBox(
            width: _cellW,
            child: Tooltip(
              message: excerpt(plainMath('${q['prompt'] ?? ''}'), 120),
              child: Center(child: _Head('Q${q['position']}')),
            ),
          ),
      ],
    );

    final rows = [
      for (final s in students)
        InkWell(
          onTap: () => context.go('/staff/students/${s['user_id']}'),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFEEF0F5))),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: _nameW,
                  child: Row(
                    children: [
                      Avatar(s['name'] as String? ?? '', radius: 15),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          s['name'] as String? ?? '',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: _stateW,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _stateTag(s),
                  ),
                ),
                SizedBox(width: _scoreW, child: _score(s)),
                for (final q in questions)
                  SizedBox(
                    width: _cellW,
                    child: Center(
                      child: _Cell(
                        cell:
                            ((s['cells'] as Map?) ?? const {})[q['id']] as Map?,
                        max: q['max_marks'] as num? ?? 0,
                        label: 'Q${q['position']}',
                        handedIn: s['submitted_at'] != null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
    ];

    final width =
        _nameW + _stateW + _scoreW + _cellW * questions.length.toDouble();

    return Panel(
      title: 'Results by student',
      subtitle: 'Select a cell to open that answer for marking.',
      action: IconButton(
        tooltip: 'Refresh',
        onPressed: onRefresh,
        icon: const Icon(Icons.refresh_rounded),
      ),
      child: students.isEmpty
          ? const Text(
              'No students on this assignment.',
              style: TextStyle(color: Ace.inkSoft),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: width > box.maxWidth ? width : box.maxWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [header, const SizedBox(height: 6), ...rows],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _Legend(Ace.good, 'Full marks'),
                    _Legend(Ace.warn, 'Some marks'),
                    _Legend(Ace.bad, 'No marks'),
                    _Legend(Color(0xFFF2A900), 'To mark', icon: true),
                    _Legend(Color(0xFFCBD2DE), 'Left blank'),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _stateTag(Map<String, dynamic> s) {
    final (label, color) = studentStateLook(
      s['state'] as String?,
      late: s['late'] == true,
    );
    final reason = s['submit_reason'];
    return Tooltip(
      message: switch (reason) {
        'time_up' => 'Handed in automatically when time ran out',
        'closed' => 'Handed in when the assignment was closed',
        _ =>
          s['submitted_at'] != null
              ? 'Handed in ${when(parseTime(s['submitted_at'])!)}'
              : s['started_at'] != null
              ? 'Started ${when(parseTime(s['started_at'])!)}'
              : '',
      },
      child: Tag(label, color: color),
    );
  }

  Widget _score(Map<String, dynamic> s) {
    final score = s['score'] as Map?;
    if (score == null) {
      return const Text('—', style: TextStyle(color: Ace.inkSoft));
    }
    final pending = (score['pending'] as num?)?.toInt() ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${marks(score['awarded'])}/${marks(score['max'])}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        if (pending > 0)
          Text(
            '$pending to mark',
            style: const TextStyle(color: Ace.warn, fontSize: 11.5),
          ),
      ],
    );
  }
}

class _Head extends StatelessWidget {
  final String text;

  const _Head(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: Ace.inkSoft,
      fontWeight: FontWeight.w700,
      fontSize: 12.5,
    ),
  );
}

class _Cell extends StatelessWidget {
  final Map? cell;
  final num max;
  final String label;
  final bool handedIn;

  const _Cell({
    required this.cell,
    required this.max,
    required this.label,
    required this.handedIn,
  });

  @override
  Widget build(BuildContext context) {
    final c = cell;
    if (c == null) {
      return Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: Color(0xFFE4E8F1),
          shape: BoxShape.circle,
        ),
      );
    }
    final awarded = c['awarded'] as num?;
    final blank = c['blank'] == true;
    final toMark = c['state'] == 'needs_review';
    final Color bg;
    final Widget inner;
    final String tip;
    if (toMark) {
      bg = Ace.amberSoft;
      inner = const Icon(Icons.rate_review_rounded, size: 16, color: Ace.warn);
      tip = '$label · to mark';
    } else if (blank) {
      bg = const Color(0xFFF0F2F6);
      inner = const Text('–', style: TextStyle(color: Ace.inkSoft));
      tip = '$label · left blank';
    } else {
      final frac = max == 0 ? 0 : (awarded ?? 0) / max;
      final color = frac >= 1
          ? Ace.good
          : frac > 0
          ? Ace.warn
          : Ace.bad;
      bg = color.withValues(alpha: 0.13);
      inner = Text(
        marks(awarded ?? 0),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      );
      tip = '$label · ${marks(awarded ?? 0)}/${marks(max)}';
    }
    return Tooltip(
      message: tip,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: c['attempt_id'] == null
              ? null
              : () => context.go('/staff/marking/${c['attempt_id']}'),
          child: SizedBox(width: 38, height: 32, child: Center(child: inner)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  final bool icon;

  const _Legend(this.color, this.label, {this.icon = false});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color.withValues(alpha: icon ? 0.25 : 0.3),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color, width: 1.2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(color: Ace.inkSoft, fontSize: 12.5)),
    ],
  );
}

class _QuestionBreakdown extends StatelessWidget {
  final List<Map<String, dynamic>> questions;
  final int submitted;

  const _QuestionBreakdown({required this.questions, required this.submitted});

  @override
  Widget build(BuildContext context) {
    return Panel(
      title: 'How each question went',
      subtitle: submitted == 0
          ? 'Fills in as students hand in.'
          : 'From $submitted hand-in${submitted == 1 ? '' : 's'}. Averages '
                'count marked answers only.',
      child: Column(
        children: [
          for (final (i, q) in questions.indexed) ...[
            if (i > 0) const Divider(height: 24, color: Color(0xFFEEF0F5)),
            _QuestionRow(q: q, submitted: submitted),
          ],
        ],
      ),
    );
  }
}

class _QuestionRow extends StatelessWidget {
  final Map<String, dynamic> q;
  final int submitted;

  const _QuestionRow({required this.q, required this.submitted});

  @override
  Widget build(BuildContext context) {
    final max = (q['max_marks'] as num?)?.toDouble() ?? 0;
    final avg = (q['average'] as num?)?.toDouble();
    final answered = (q['answered'] as num?)?.toInt() ?? 0;
    final toMark = (q['to_mark'] as num?)?.toInt() ?? 0;
    final frac = avg == null || max == 0 ? null : avg / max;
    final color = frac == null
        ? Ace.inkSoft
        : frac >= 0.7
        ? Ace.good
        : frac >= 0.4
        ? Ace.warn
        : Ace.bad;
    final wide = MediaQuery.sizeOf(context).width >= 760;

    final stats = SizedBox(
      width: wide ? 220 : double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            avg == null
                ? 'No marks yet'
                : 'Average ${marks(avg)} of ${marks(max)}',
            style: TextStyle(fontWeight: FontWeight.w800, color: color),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 7,
              value: frac ?? 0,
              backgroundColor: const Color(0xFFEDEFF5),
              color: color,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              Tag('$answered/$submitted answered'),
              if (toMark > 0) Tag('$toMark to mark', color: Ace.warn),
            ],
          ),
        ],
      ),
    );

    final body = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (q['topic_ref'] != null)
                Tag('${q['topic_ref']} ${q['topic_title']}', color: Ace.navy),
              Tag(
                kindLabel(q['kind'] as String?),
                icon: kindIcon(q['kind'] as String?),
              ),
              Tag('${marks(max)} marks'),
            ],
          ),
          const SizedBox(height: 6),
          MathText(
            excerpt('${q['prompt'] ?? ''}', 260),
            style: const TextStyle(height: 1.45),
          ),
          if (!wide) ...[const SizedBox(height: 10), stats],
        ],
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Ace.navy,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '${q['position']}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        body,
        if (wide) ...[const SizedBox(width: 20), stats],
      ],
    );
  }
}

class _AddStudentsDialog extends StatefulWidget {
  final Set<String> exclude;

  const _AddStudentsDialog({required this.exclude});

  @override
  State<_AddStudentsDialog> createState() => _AddStudentsDialogState();
}

class _AddStudentsDialogState extends State<_AddStudentsDialog> {
  late final Future<List<Map<String, dynamic>>> _people = AceApi.instance
      .schoolPeople();
  final Set<String> _picked = {};
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add students'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _people,
          builder: (context, snap) {
            if (snap.hasError) return Text(AceApi.message(snap.error!));
            if (!snap.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: Ace.amber),
              );
            }
            final q = _search.text.trim().toLowerCase();
            final options = [
              for (final p in snap.data!)
                if (p['role'] == 'student' &&
                    !widget.exclude.contains(p['user_id']) &&
                    (q.isEmpty || '${p['name']}'.toLowerCase().contains(q)))
                  p,
            ];
            return Column(
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Search students',
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: options.isEmpty
                      ? const Center(
                          child: Text(
                            'Everyone in your school is already on this '
                            'assignment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Ace.inkSoft),
                          ),
                        )
                      : ListView(
                          children: [
                            for (final p in options)
                              CheckboxListTile(
                                dense: true,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                value: _picked.contains(p['user_id']),
                                title: Text(p['name'] as String? ?? ''),
                                onChanged: (v) => setState(() {
                                  final id = p['user_id'] as String;
                                  v == true
                                      ? _picked.add(id)
                                      : _picked.remove(id);
                                }),
                              ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _picked.isEmpty
              ? null
              : () => Navigator.pop(context, _picked.toList()),
          child: Text(_picked.isEmpty ? 'Add' : 'Add ${_picked.length}'),
        ),
      ],
    );
  }
}
