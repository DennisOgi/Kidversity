import 'package:flutter/material.dart';

import '../data/api.dart';
import '../data/when.dart';
import '../theme.dart';

/// Assignment settings: who, when, how long, and when results show.
/// Returns the new assignment id, or null when cancelled.
Future<String?> showAssignDialog(
  BuildContext context, {
  required String quizId,
  required String quizTitle,
  required int questionCount,
  required int maxMarks,
  String? classId,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AssignDialog(
    quizId: quizId,
    quizTitle: quizTitle,
    questionCount: questionCount,
    maxMarks: maxMarks,
    classId: classId,
  ),
);

/// A date, then a time, from today up to a year ahead. Null if cancelled.
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: initial.isBefore(now) ? now : initial,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class _AssignDialog extends StatefulWidget {
  final String quizId;
  final String quizTitle;
  final int questionCount;
  final int maxMarks;
  final String? classId;

  const _AssignDialog({
    required this.quizId,
    required this.quizTitle,
    required this.questionCount,
    required this.maxMarks,
    this.classId,
  });

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

const _limits = [null, 10, 15, 20, 30, 45, 60, 90, 120];

class _AssignDialogState extends State<_AssignDialog> {
  late final _title = TextEditingController(text: widget.quizTitle);
  final _search = TextEditingController();
  List<Map<String, dynamic>> _classes = const [];
  List<Map<String, dynamic>> _students = const [];
  late String? _classId = widget.classId;
  final Set<String> _picked = {};
  bool _pickStudents = false;
  bool _startNow = true;
  DateTime _opens = DateTime.now();
  DateTime? _due;
  int? _limit;
  bool _allowLate = false;
  bool _calculator = true;
  bool _shuffle = false;
  String _release = 'after_submit';
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    // Default due: one week from now at 18:00.
    _due = DateTime(now.year, now.month, now.day + 7, 18);
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        AceApi.instance.classes(),
        AceApi.instance.schoolPeople(),
      ]);
      _classes = r[0];
      _students = [
        for (final p in r[1])
          if (p['role'] == 'student') p,
      ];
      if (_classId == null && _classes.isNotEmpty) {
        _classId = _classes.first['id'] as String;
      }
      if (_classes.isEmpty) _pickStudents = true;
    } catch (e) {
      _error = AceApi.message(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<DateTime?> _pick(DateTime initial) => pickDateTime(context, initial);

  int get _targetCount {
    final fromClass = _classId == null
        ? 0
        : ((_classes.firstWhere(
                        (c) => c['id'] == _classId,
                        orElse: () => const {},
                      )['students']
                      as num?)
                  ?.toInt() ??
              0);
    return fromClass + _picked.length;
  }

  Future<void> _save() async {
    final opens = _startNow ? null : _opens;
    if (_classId == null && _picked.isEmpty) {
      setState(() => _error = 'Choose a class or pick at least one student.');
      return;
    }
    if (_due != null) {
      if (!_due!.isAfter(DateTime.now())) {
        setState(() => _error = 'The due time must be in the future.');
        return;
      }
      if (opens != null && !_due!.isAfter(opens)) {
        setState(() => _error = 'The due time must be after the start time.');
        return;
      }
    }
    if (_release == 'after_due' && _due == null) {
      setState(() => _error = 'Set a due time to release results after it.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = await AceApi.instance.assignQuiz(
        quizId: widget.quizId,
        classId: _classId,
        students: _picked.toList(),
        opensAt: opens,
        dueAt: _due,
        timeLimitMinutes: _limit,
        allowLate: _allowLate,
        allowCalculator: _calculator,
        shuffle: _shuffle,
        resultsRelease: _release,
        title: _title.text.trim(),
      );
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = AceApi.message(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Assign quiz'),
          Text(
            '${widget.questionCount} question'
            '${widget.questionCount == 1 ? '' : 's'} · ${widget.maxMarks} marks',
            style: const TextStyle(
              color: Ace.inkSoft,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: _loading
            ? const SizedBox(
                height: 200,
                child: Center(
                  child: CircularProgressIndicator(color: Ace.amber),
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _title,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Title students see',
                      ),
                    ),
                    _Section('Who'),
                    if (_classes.isNotEmpty)
                      DropdownButtonFormField<String?>(
                        initialValue: _classId,
                        decoration: const InputDecoration(labelText: 'Class'),
                        items: [
                          for (final c in _classes)
                            DropdownMenuItem(
                              value: c['id'] as String,
                              child: Text(
                                '${c['name']} · ${c['students']} students',
                              ),
                            ),
                          const DropdownMenuItem(
                            value: null,
                            child: Text('No class: chosen students only'),
                          ),
                        ],
                        onChanged: (v) => setState(() {
                          _classId = v;
                          if (v == null) _pickStudents = true;
                        }),
                      )
                    else
                      const _Hint(
                        'You have no classes yet, so pick students below. '
                        'Create classes under Assignments → Classes.',
                      ),
                    if (_classes.isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _pickStudents,
                        onChanged: (v) => setState(() => _pickStudents = v),
                        title: Text(
                          _classId == null
                              ? 'Choose students'
                              : 'Also set it for other students',
                        ),
                      ),
                    if (_pickStudents) _studentPicker(),
                    _Section('When'),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        _DateField(
                          label: 'Starts',
                          value: _startNow ? 'Now' : when(_opens),
                          onTap: () async {
                            final t = await _pick(
                              _startNow
                                  ? DateTime.now().add(const Duration(hours: 1))
                                  : _opens,
                            );
                            if (t != null) {
                              setState(() {
                                _opens = t;
                                _startNow = false;
                              });
                            }
                          },
                          onClear: _startNow
                              ? null
                              : () => setState(() => _startNow = true),
                        ),
                        _DateField(
                          label: 'Due',
                          value: _due == null ? 'No due time' : when(_due!),
                          onTap: () async {
                            final t = await _pick(
                              _due ??
                                  DateTime.now().add(const Duration(days: 7)),
                            );
                            if (t != null) setState(() => _due = t);
                          },
                          onClear: _due == null
                              ? null
                              : () => setState(() {
                                  _due = null;
                                  if (_release == 'after_due') {
                                    _release = 'after_submit';
                                  }
                                }),
                        ),
                        SizedBox(
                          width: 200,
                          child: DropdownButtonFormField<int?>(
                            initialValue: _limit,
                            decoration: const InputDecoration(
                              labelText: 'Time limit',
                              prefixIcon: Icon(Icons.timer_outlined),
                            ),
                            items: [
                              for (final m in _limits)
                                DropdownMenuItem(
                                  value: m,
                                  child: Text(m == null ? 'None' : minutes(m)),
                                ),
                            ],
                            onChanged: (v) => setState(() => _limit = v),
                          ),
                        ),
                      ],
                    ),
                    if (_limit != null)
                      _Hint(
                        'Each student gets ${minutes(_limit!)} from when they '
                        'press Start. Work is handed in automatically when '
                        'time runs out.',
                      ),
                    if (_due != null)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _allowLate,
                        onChanged: (v) => setState(() => _allowLate = v),
                        title: const Text('Accept late work'),
                        subtitle: const Text(
                          'Students can still start after the due time; '
                          'their work is marked late.',
                        ),
                      ),
                    _Section('During the quiz'),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _calculator,
                      onChanged: (v) => setState(() => _calculator = v),
                      secondary: const Icon(Icons.calculate_rounded),
                      title: const Text('Allow calculator'),
                      subtitle: const Text(
                        'A scientific calculator built into the quiz.',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _shuffle,
                      onChanged: (v) => setState(() => _shuffle = v),
                      secondary: const Icon(Icons.shuffle_rounded),
                      title: const Text('Shuffle question order'),
                      subtitle: const Text(
                        'Each student gets the questions in a different order.',
                      ),
                    ),
                    _Section('Students see their results'),
                    RadioGroup<String>(
                      groupValue: _release,
                      onChanged: (v) => setState(() => _release = v!),
                      child: Column(
                        children: [
                          const RadioListTile(
                            contentPadding: EdgeInsets.zero,
                            value: 'after_submit',
                            title: Text('As soon as they hand in'),
                          ),
                          RadioListTile(
                            contentPadding: EdgeInsets.zero,
                            value: 'after_due',
                            enabled: _due != null,
                            title: const Text('After the due time'),
                            subtitle: _due == null
                                ? const Text('Set a due time first.')
                                : null,
                          ),
                          const RadioListTile(
                            contentPadding: EdgeInsets.zero,
                            value: 'manual',
                            title: Text('When I release them'),
                          ),
                        ],
                      ),
                    ),
                    const _Hint(
                      'Multiple-choice answers are marked automatically. '
                      'Numeric and written answers go to your marking queue; '
                      'scores update as you mark.',
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Ace.bad,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _loading || _saving ? null : _save,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: Text(
            _saving
                ? 'Assigning…'
                : _targetCount == 0
                ? 'Assign'
                : 'Assign to $_targetCount',
          ),
        ),
      ],
    );
  }

  Widget _studentPicker() {
    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final s in _students)
        if (q.isEmpty || '${s['name']}'.toLowerCase().contains(q)) s,
    ];
    return Container(
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        border: Border.all(color: Ace.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search students',
                suffixText: '${_picked.length} picked',
              ),
            ),
          ),
          SizedBox(
            height: 180,
            child: shown.isEmpty
                ? const Center(
                    child: Text(
                      'No students found.',
                      style: TextStyle(color: Ace.inkSoft),
                    ),
                  )
                : ListView(
                    children: [
                      for (final s in shown)
                        CheckboxListTile(
                          dense: true,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _picked.contains(s['user_id']),
                          title: Text(s['name'] as String? ?? ''),
                          onChanged: (v) => setState(() {
                            final id = s['user_id'] as String;
                            v == true ? _picked.add(id) : _picked.remove(id);
                          }),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String text;

  const _Section(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w800,
          color: Ace.inkSoft,
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Ace.paper,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 17, color: Ace.inkSoft),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.event_rounded),
            suffixIcon: onClear == null
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onClear,
                  ),
          ),
          child: Text(value, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}
