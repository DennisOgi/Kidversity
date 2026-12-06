import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/api.dart';
import '../data/options.dart';
import '../data/when.dart';
import '../theme.dart';
import '../widgets/calculator.dart';
import '../widgets/effects.dart';
import '../widgets/math_text.dart';
import '../widgets/page.dart';

/// A task set by a teacher: a short intro (nothing starts until the student
/// presses Start), the sitting itself, and the results once handed in.
class TaskScreen extends StatefulWidget {
  final String assignmentId;

  const TaskScreen({super.key, required this.assignmentId});

  @override
  State<TaskScreen> createState() => _TaskScreenState();
}

enum _Stage { loading, intro, sitting, result, error }

class _TaskScreenState extends State<TaskScreen> {
  _Stage _stage = _Stage.loading;
  Map<String, dynamic>? _task;
  Map<String, dynamic>? _sitting;
  Map<String, dynamic>? _result;
  String? _error;
  bool _starting = false;

  String get _id => widget.assignmentId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _stage = _Stage.loading;
      _error = null;
    });
    try {
      final tasks = await AceApi.instance.myTasks();
      final task = tasks.where((t) => t['id'] == _id).firstOrNull;
      _task = task;
      final state = task?['state'] as String?;
      if (task == null ||
          const {'submitted', 'missed', 'time_up'}.contains(state)) {
        await _showResult();
      } else if (state == 'in_progress') {
        await _open();
      } else {
        if (mounted) setState(() => _stage = _Stage.intro);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = AceApi.message(e);
          _stage = _Stage.error;
        });
      }
    }
  }

  Future<void> _open() async {
    setState(() => _starting = true);
    try {
      final s = await AceApi.instance.openAssignment(_id);
      if (mounted) {
        setState(() {
          _sitting = s;
          _stage = _Stage.sitting;
        });
      }
    } catch (e) {
      final text = '$e';
      if (text.contains('ALREADY_SUBMITTED') || text.contains('CLOSED')) {
        await _showResult();
      } else if (mounted) {
        setState(() {
          _error = AceApi.message(e);
          _stage = _task == null ? _Stage.error : _Stage.intro;
        });
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _showResult([Map<String, dynamic>? already]) async {
    final r = already ?? await AceApi.instance.assignmentResult(_id);
    if (mounted) {
      setState(() {
        _result = r;
        _stage = _Stage.result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    switch (_stage) {
      case _Stage.loading:
        return const AcePage(
          backTo: '/',
          children: [
            Padding(
              padding: EdgeInsets.all(64),
              child: Center(child: CircularProgressIndicator(color: Ace.amber)),
            ),
          ],
        );
      case _Stage.error:
        return AcePage(
          backTo: '/',
          children: [
            AceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_error ?? 'This task could not be opened.'),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _load,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ],
        );
      case _Stage.intro:
        return _Intro(
          task: _task!,
          starting: _starting,
          error: _error,
          onStart: _open,
        );
      case _Stage.sitting:
        return CalculatorHost(
          enabled: _sitting!['allow_calculator'] == true,
          child: _Sitting(
            data: _sitting!,
            onDone: (result) => _showResult(result),
          ),
        );
      case _Stage.result:
        return _Result(data: _result!, onRefresh: () => _showResult());
    }
  }
}

// Intro --------------------------------------------------------------------------

class _Intro extends StatelessWidget {
  final Map<String, dynamic> task;
  final bool starting;
  final String? error;
  final VoidCallback onStart;

  const _Intro({
    required this.task,
    required this.starting,
    required this.error,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    final subject = task['subject'] as String? ?? '';
    final color = Ace.subject(subject);
    final limit = (task['time_limit'] as num?)?.toInt();
    final due = parseTime(task['due_at']);
    final opens = parseTime(task['opens_at']);
    final upcoming = task['state'] == 'upcoming';
    final late = task['state'] == 'late';

    Widget fact(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );

    return AcePage(
      backTo: '/',
      header: HeroBand(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${task['stage']} $subject · set by your teacher',
              style: const TextStyle(
                color: Color(0xFFC9D3E6),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              task['title'] as String? ?? '',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
      children: [
        Reveal(
          child: AceCard(
            accent: color,
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Before you start',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                fact(
                  Icons.help_outline_rounded,
                  '${task['questions']} questions, '
                  '${marks(task['max_marks'])} marks in total.',
                ),
                fact(
                  Icons.timer_outlined,
                  limit == null
                      ? 'Not timed. You can leave and come back; your answers '
                            'are saved as you go.'
                      : 'You have ${minutes(limit)} once you press Start. The '
                            'clock keeps running if you leave the page, and '
                            'your work is handed in when it runs out.',
                ),
                if (due != null)
                  fact(
                    Icons.event_rounded,
                    late
                        ? 'This was due ${when(due)}. Your teacher still '
                              'accepts it, marked as late.'
                        : 'Due ${when(due)} (${relative(due)}).',
                  ),
                fact(
                  Icons.calculate_outlined,
                  task['allow_calculator'] == true
                      ? 'A calculator is available on screen.'
                      : 'No calculator for this one.',
                ),
                fact(
                  Icons.visibility_outlined,
                  switch (task['results_release']) {
                    'after_due' =>
                      'Marks and answers are shown after the due time.',
                    'manual' =>
                      'Your teacher will release marks and answers when ready.',
                    _ => 'You see your marks and the answers when you hand in.',
                  },
                ),
                fact(
                  Icons.edit_note_rounded,
                  'Show your working: written answers are marked by your '
                  'teacher, method marks included.',
                ),
                const SizedBox(height: 10),
                if (error != null) ...[
                  Text(error!, style: const TextStyle(color: Ace.bad)),
                  const SizedBox(height: 10),
                ],
                if (upcoming)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Ace.amberSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      opens == null
                          ? 'This task has not opened yet.'
                          : 'Opens ${when(opens)} (${relative(opens)}).',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: starting ? null : onStart,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      starting
                          ? 'Starting…'
                          : limit == null
                          ? 'Start'
                          : 'Start the ${minutes(limit)} timer',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// Sitting ------------------------------------------------------------------------

class _Answer {
  final answer = TextEditingController();
  final unit = TextEditingController();
  final working = TextEditingController();
  String? option;

  void dispose() {
    answer.dispose();
    unit.dispose();
    working.dispose();
  }

  num? get number =>
      num.tryParse(answer.text.trim().replaceAll(',', '').replaceAll(' ', ''));

  bool get badNumber => answer.text.trim().isNotEmpty && number == null;

  bool get answered =>
      number != null ||
      (option?.isNotEmpty ?? false) ||
      working.text.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
    'final_answer': ?number,
    if (unit.text.trim().isNotEmpty) 'unit': unit.text.trim(),
    if (working.text.trim().isNotEmpty) 'working_text': working.text,
    'option': ?option,
  };
}

enum _Save { saved, saving, dirty, failed }

class _Sitting extends StatefulWidget {
  final Map<String, dynamic> data;
  final ValueChanged<Map<String, dynamic>?> onDone;

  const _Sitting({required this.data, required this.onDone});

  @override
  State<_Sitting> createState() => _SittingState();
}

class _SittingState extends State<_Sitting> {
  late final List<Map<String, dynamic>> _questions = [
    for (final q in (widget.data['questions'] as List? ?? const []))
      Map<String, dynamic>.from(q as Map),
  ];
  final Map<String, _Answer> _answers = {};
  int _index = 0;

  /// Server time minus device time, so the countdown is right even when the
  /// device clock is not.
  late final Duration _skew;
  late final DateTime? _deadline = parseTime(widget.data['deadline_at']);
  Timer? _tick;
  Timer? _debounce;
  Timer? _periodic;
  _Save _save = _Save.saved;
  DateTime? _savedAt;
  bool _finishing = false;
  final Set<int> _warned = {};

  @override
  void initState() {
    super.initState();
    final server = parseTime(widget.data['server_now']);
    _skew = server == null ? Duration.zero : server.difference(DateTime.now());
    _savedAt = parseTime(widget.data['saved_at']);
    final saved = (widget.data['answers'] as Map?) ?? const {};
    for (final q in _questions) {
      final a = _Answer();
      final id = q['id'] as String;
      final s = saved[id] as Map?;
      a.unit.text = '${s?['unit'] ?? q['answer_unit'] ?? ''}';
      if (s != null) {
        if (s['final_answer'] != null) a.answer.text = '${s['final_answer']}';
        a.working.text = '${s['working_text'] ?? ''}';
        a.option = s['option'] as String?;
      }
      for (final c in [a.answer, a.unit, a.working]) {
        c.addListener(_changed);
      }
      _answers[id] = a;
    }
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    _periodic = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_save == _Save.dirty || _save == _Save.failed) _persist();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _debounce?.cancel();
    _periodic?.cancel();
    for (final a in _answers.values) {
      a.dispose();
    }
    super.dispose();
  }

  DateTime get _now => DateTime.now().add(_skew);

  Duration? get _left => _deadline?.difference(_now);

  Map<String, dynamic> get _payload => {
    for (final e in _answers.entries) e.key: e.value.toJson(),
  };

  void _changed() {
    if (_finishing) return;
    // Rebuild every time: the navigator and number checks follow the text.
    setState(() => _save = _Save.dirty);
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), _persist);
  }

  Future<void> _persist() async {
    if (_finishing || !mounted) return;
    _debounce?.cancel();
    setState(() => _save = _Save.saving);
    try {
      final r = await AceApi.instance.saveAnswers(
        widget.data['id'] as String,
        _payload,
      );
      if (!mounted) return;
      if (r['status'] == 'submitted') {
        _finishing = true;
        widget.onDone(null);
        return;
      }
      setState(() {
        _save = _Save.saved;
        _savedAt = parseTime(r['saved_at']) ?? DateTime.now();
      });
    } catch (_) {
      if (mounted) setState(() => _save = _Save.failed);
    }
  }

  void _onTick() {
    final left = _left;
    if (left == null || _finishing) return;
    final mins = left.inMinutes;
    for (final w in const [5, 1]) {
      if (mins < w && !_warned.contains(w) && left.inSeconds > 0) {
        _warned.add(w);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Ace.warn,
            content: Text(
              w == 1
                  ? 'Under a minute left. Your answers hand in automatically.'
                  : 'Five minutes left.',
            ),
          ),
        );
      }
    }
    if (left.inSeconds <= 0) {
      _handIn(auto: true);
    } else {
      setState(() {});
    }
  }

  Future<void> _confirmHandIn() async {
    final blank = _answers.values.where((a) => !a.answered).length;
    final bad = _answers.values.where((a) => a.badNumber).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hand in now?'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            [
              if (blank > 0)
                '$blank question${blank == 1 ? ' is' : 's are'} still blank.',
              if (bad > 0)
                '$bad final answer${bad == 1 ? ' is' : 's are'} not a number '
                    'and will not be counted as a final answer.',
              'You cannot change your answers after handing in.',
            ].join(' '),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hand in'),
          ),
        ],
      ),
    );
    if (ok == true) await _handIn();
  }

  Future<void> _handIn({bool auto = false}) async {
    if (_finishing) return;
    setState(() => _finishing = true);
    _tick?.cancel();
    _debounce?.cancel();
    try {
      final r = await AceApi.instance.submitAssignment(
        widget.data['id'] as String,
        _payload,
      );
      if (auto && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('Time is up. Your answers have been handed in.'),
          ),
        );
      }
      widget.onDone(r);
    } catch (e) {
      if (!mounted) return;
      // Already handed in (by the clock or a closed assignment): show it.
      if ('$e'.contains('ALREADY') || '$e'.contains('NOT_STARTED')) {
        widget.onDone(null);
        return;
      }
      setState(() => _finishing = false);
      if (!auto) {
        _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
      } else {
        // Retry soon: the server hands in the last saved answers anyway.
        Timer(const Duration(seconds: 5), () {
          if (mounted) _handIn(auto: true);
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(AceApi.message(e)),
        ),
      );
    }
  }

  Future<void> _leave() async {
    if (_save != _Save.saved) await _persist();
    if (mounted) goBack(context, '/');
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final q = _questions.isEmpty ? null : _questions[_index];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Ace.paper,
        appBar: _bar(wide),
        body: _finishing
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Ace.amber),
                    SizedBox(height: 16),
                    Text('Handing in…'),
                  ],
                ),
              )
            : q == null
            ? const Center(child: Text('This task has no questions.'))
            : wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 250, child: _navigator(vertical: true)),
                  Expanded(child: _questionView(q)),
                ],
              )
            : Column(
                children: [
                  _navigator(vertical: false),
                  Expanded(child: _questionView(q)),
                ],
              ),
      ),
    );
  }

  PreferredSizeWidget _bar(bool wide) {
    final left = _left;
    final urgent = left != null && left.inMinutes < 5;
    return AppBar(
      backgroundColor: Ace.navy,
      foregroundColor: Colors.white,
      toolbarHeight: 64,
      leading: IconButton(
        tooltip: 'Save and leave',
        onPressed: _finishing ? null : _leave,
        icon: const Icon(Icons.close_rounded),
      ),
      titleSpacing: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.data['title'] as String? ?? '',
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          Text(
            _saveText(),
            style: TextStyle(
              fontSize: 12,
              color: _save == _Save.failed
                  ? const Color(0xFFFCA5A5)
                  : const Color(0xFFC9D3E6),
            ),
          ),
        ],
      ),
      actions: [
        if (left != null)
          Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: urgent ? Ace.bad : Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.timer_outlined, size: 18, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  countdown(left),
                  style: GoogleFonts.spaceGrotesk(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(width: 10),
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Center(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Ace.amber,
                foregroundColor: Ace.navy,
                padding: EdgeInsets.symmetric(
                  horizontal: wide ? 20 : 14,
                  vertical: 12,
                ),
              ),
              onPressed: _finishing ? null : _confirmHandIn,
              child: const Text('Hand in'),
            ),
          ),
        ),
      ],
    );
  }

  String _saveText() => switch (_save) {
    _Save.saving => 'Saving…',
    _Save.dirty => 'Unsaved changes',
    _Save.failed => 'Not saved: check your connection. Retrying…',
    _Save.saved =>
      _savedAt == null ? 'Answers save as you go' : 'Saved ${clock(_savedAt!)}',
  };

  Widget _navigator({required bool vertical}) {
    final answered = _answers.values.where((a) => a.answered).length;
    final dots = [
      for (final (i, q) in _questions.indexed)
        _NavDot(
          number: i + 1,
          current: i == _index,
          answered: _answers[q['id']]!.answered,
          onTap: () => setState(() => _index = i),
        ),
    ];
    if (!vertical) {
      return Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final d in dots)
                Padding(padding: const EdgeInsets.only(right: 8), child: d),
            ],
          ),
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 20, 0, 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Ace.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Questions',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '$answered of ${_questions.length} answered',
            style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: dots),
          const SizedBox(height: 18),
          const Divider(height: 1, color: Ace.line),
          const SizedBox(height: 14),
          Text(
            widget.data['instructions'] as String? ??
                'Answer in any order. Your work saves as you type.',
            style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _questionView(Map<String, dynamic> q) {
    final a = _answers[q['id']]!;
    final kind = q['kind'] as String?;
    final choices = parseChoices(q['options']);
    final parts = [
      for (final p in (q['parts'] as List? ?? const []))
        if ((p as Map)['prompt_markdown'] != null) p,
    ];
    final last = _index == _questions.length - 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AceCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Question ${_index + 1} of ${_questions.length}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Ace.maths,
                              ),
                            ),
                          ),
                          AceChip(
                            '${marks(q['max_marks'])} mark'
                            '${q['max_marks'] == 1 ? '' : 's'}',
                            color: Ace.inkSoft,
                            background: Ace.line,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      MathText(
                        q['prompt_markdown'] as String? ?? '',
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.55,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      for (final p in parts) ...[
                        const SizedBox(height: 10),
                        MathText(
                          '(${p['label']}) ${p['prompt_markdown']}'
                          '${p['marks'] == null ? '' : '  [${p['marks']}]'}',
                          style: const TextStyle(fontSize: 16, height: 1.5),
                        ),
                      ],
                      const SizedBox(height: 20),
                      if (choices.isNotEmpty)
                        for (final c in choices)
                          _ChoiceTile(
                            choice: c,
                            selected: a.option == c.label,
                            onTap: () {
                              setState(
                                () => a.option = a.option == c.label
                                    ? null
                                    : c.label,
                              );
                              _changed();
                            },
                          ),
                      if (choices.isEmpty || kind != 'multiple_choice') ...[
                        if (choices.isNotEmpty) const SizedBox(height: 12),
                        Text(
                          kind == 'numeric'
                              ? 'Working'
                              : 'Your answer, with working',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: a.working,
                          minLines: 5,
                          maxLines: 16,
                          maxLength: 8000,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 15,
                          ),
                          decoration: const InputDecoration(
                            hintText:
                                'One step per line, e.g. x^2 - 9x + 20 = 0',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ],
                      if (kind == 'numeric') ...[
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: a.answer,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                      signed: true,
                                    ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9eE.+\-, ]'),
                                  ),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Final answer',
                                  errorText: a.badNumber
                                      ? 'Type a number, e.g. 6.32e3 or -31'
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: a.unit,
                                decoration: const InputDecoration(
                                  labelText: 'Unit',
                                  hintText: 'none',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_index > 0)
                      Flexible(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => _index--),
                          icon: const Icon(Icons.arrow_back_rounded, size: 18),
                          label: const Text('Previous'),
                        ),
                      ),
                    const Spacer(),
                    Flexible(
                      child: !last
                          ? FilledButton.icon(
                              onPressed: () => setState(() => _index++),
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                              ),
                              label: const Text('Next'),
                            )
                          : FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Ace.amber,
                                foregroundColor: Ace.navy,
                              ),
                              onPressed: _confirmHandIn,
                              icon: const Icon(Icons.check_rounded, size: 18),
                              label: Text(
                                MediaQuery.sizeOf(context).width < 600
                                    ? 'Hand in'
                                    : 'Review and hand in',
                              ),
                            ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _NavDot extends StatelessWidget {
  final int number;
  final bool current;
  final bool answered;
  final VoidCallback onTap;

  const _NavDot({
    required this.number,
    required this.current,
    required this.answered,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Question $number${answered ? ' · answered' : ''}',
      child: Material(
        color: answered ? Ace.navy : Colors.white,
        shape: CircleBorder(
          side: BorderSide(
            color: current ? Ace.amber : (answered ? Ace.navy : Ace.line),
            width: current ? 3 : 1.5,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: Text(
                '$number',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: answered ? Colors.white : Ace.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  final Choice choice;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceTile({
    required this.choice,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? Ace.mathsSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? Ace.maths : Ace.line,
            width: selected ? 2 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? Ace.maths : Ace.paper,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    choice.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : Ace.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: MathText(
                    choice.text,
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Result -------------------------------------------------------------------------

class _Result extends StatelessWidget {
  final Map<String, dynamic> data;
  final Future<void> Function() onRefresh;

  const _Result({required this.data, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    final subject = data['subject'] as String? ?? '';
    final color = Ace.subject(subject);
    final released = data['released'] == true;
    final state = data['state'] as String?;
    final submitted = parseTime(data['submitted_at']);
    final score = data['score'] as Map?;
    final questions = [
      for (final q in (data['questions'] as List? ?? const []))
        Map<String, dynamic>.from(q as Map),
    ];
    final pending = (score?['pending'] as num?)?.toInt() ?? 0;
    final awarded = (score?['awarded'] as num?) ?? 0;
    final max = (score?['max'] as num?) ?? 0;
    final due = parseTime(data['due_at']);

    final String headline;
    final String detail;
    if (state == 'missed') {
      headline = 'Missed';
      detail = 'This task closed before you started it.';
    } else if (submitted == null) {
      headline = 'Not handed in';
      detail = 'Open it from your home page to carry on.';
    } else {
      headline = 'Handed in';
      detail = [
        when(submitted),
        if (data['late'] == true) 'late',
        if (data['submit_reason'] == 'time_up') 'when time ran out',
        if (data['submit_reason'] == 'closed') 'when your teacher closed it',
      ].join(' · ');
    }

    return AcePage(
      backTo: '/',
      onRefresh: onRefresh,
      header: HeroBand(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${data['stage']} $subject · $headline',
                    style: const TextStyle(
                      color: Color(0xFFC9D3E6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data['title'] as String? ?? '',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail,
                    style: const TextStyle(color: Color(0xFFC9D3E6)),
                  ),
                ],
              ),
            ),
            if (released && score != null)
              ProgressRing(
                value: max == 0 ? 0 : (awarded / max).toDouble(),
                size: 96,
                stroke: 8,
                color: Ace.amber,
                track: Colors.white24,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      marks(awarded),
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    Text(
                      'of ${marks(max)}',
                      style: const TextStyle(
                        color: Color(0xFFC9D3E6),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      children: [
        if (submitted != null && !released)
          Reveal(
            child: AceCard(
              accent: Ace.amber,
              child: Row(
                children: [
                  const Icon(Icons.hourglass_top_rounded, color: Ace.warn),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(switch (data['results_release']) {
                      'after_due' when due != null =>
                        'Marks and answers appear after the due time, '
                            '${when(due)}.',
                      _ =>
                        'Your teacher will release marks and answers when '
                            'they are ready. Your answers are below.',
                    }, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        if (released && pending > 0)
          AceCard(
            accent: Ace.maths,
            child: Text(
              '$pending answer${pending == 1 ? ' is' : 's are'} still being '
              'marked by your teacher. Your total will go up as they mark.',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        for (final (i, q) in questions.indexed)
          Reveal(
            delay: Duration(milliseconds: 40 * i.clamp(0, 8)),
            child: _ReviewCard(
              number: i + 1,
              q: q,
              released: released,
              color: color,
            ),
          ),
        Center(
          child: OutlinedButton.icon(
            onPressed: () => context.go('/'),
            icon: const Icon(Icons.home_rounded, size: 18),
            label: const Text('Back to home'),
          ),
        ),
      ],
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final int number;
  final Map<String, dynamic> q;
  final bool released;
  final Color color;

  const _ReviewCard({
    required this.number,
    required this.q,
    required this.released,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final r = (q['response'] as Map?) ?? const {};
    final key = q['key'] as Map?;
    final review = q['review'] as Map?;
    final awarded = q['awarded'] as num?;
    final max = q['max_marks'] as num? ?? 0;
    final toMark = q['state'] == 'needs_review';
    final choices = parseChoices(q['options']);
    final blank =
        r['final_answer'] == null &&
        '${r['option'] ?? ''}'.isEmpty &&
        '${r['working_text'] ?? ''}'.trim().isEmpty;

    Widget? badge;
    if (released) {
      if (toMark) {
        badge = const AceChip(
          'Being marked',
          color: Ace.warn,
          background: Ace.warnSoft,
          icon: Icons.hourglass_top_rounded,
        );
      } else if (awarded != null) {
        final full = awarded >= max;
        final some = awarded > 0;
        badge = AceChip(
          '${marks(awarded)}/${marks(max)}',
          color: full
              ? Ace.good
              : some
              ? Ace.warn
              : Ace.bad,
          background: full
              ? Ace.goodSoft
              : some
              ? Ace.warnSoft
              : Ace.badSoft,
          icon: full ? Icons.check_rounded : null,
        );
      }
    }

    return AceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Question $number',
                style: TextStyle(fontWeight: FontWeight.w800, color: color),
              ),
              const Spacer(),
              badge ??
                  AceChip(
                    '[${marks(max)}]',
                    color: Ace.inkSoft,
                    background: Ace.line,
                  ),
            ],
          ),
          const SizedBox(height: 10),
          MathText(
            q['prompt_markdown'] as String? ?? '',
            style: const TextStyle(fontSize: 16.5, height: 1.5),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Ace.paper,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YOUR ANSWER',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: Ace.inkSoft,
                  ),
                ),
                const SizedBox(height: 6),
                if (blank)
                  const Text(
                    'Left blank',
                    style: TextStyle(color: Ace.inkSoft),
                  ),
                if ('${r['option'] ?? ''}'.isNotEmpty)
                  MathText(
                    '${r['option']}. ${choices.where((c) => c.label == r['option']).firstOrNull?.text ?? ''}',
                  ),
                if ('${r['working_text'] ?? ''}'.trim().isNotEmpty)
                  Text(
                    '${r['working_text']}',
                    style: const TextStyle(fontFamily: 'monospace'),
                  ),
                if (r['final_answer'] != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Final answer: ${r['final_answer']} ${r['unit'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ],
            ),
          ),
          if (review != null && '${review['comment'] ?? ''}'.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Ace.mathsSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.forum_rounded, color: Ace.maths, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          review['by'] == null
                              ? 'Your teacher'
                              : '${review['by']}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        Text('${review['comment']}'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (released && key != null)
            _KeyBlock(keyData: key, choices: choices),
        ],
      ),
    );
  }
}

class _KeyBlock extends StatelessWidget {
  final Map keyData;
  final List<Choice> choices;

  const _KeyBlock({required this.keyData, required this.choices});

  @override
  Widget build(BuildContext context) {
    final steps = (keyData['worked_solution'] as List?) ?? const [];
    final option = keyData['correct_option'] as String?;
    final answer =
        keyData['answer'] as String? ??
        (option != null
            ? '$option. ${choices.where((c) => c.label == option).firstOrNull?.text ?? ''}'
            : keyData['value'] != null
            ? '${keyData['value']} ${keyData['unit'] ?? ''}'
            : null);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 6),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: const Text(
          'Answer and worked solution',
          style: TextStyle(fontWeight: FontWeight.w700, color: Ace.good),
        ),
        leading: const Icon(Icons.lightbulb_outline_rounded, color: Ace.good),
        children: [
          if (answer != null)
            MathText(
              'Answer: $answer',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: MathText('${i + 1}. $s'),
            ),
        ],
      ),
    );
  }
}

// Home list ----------------------------------------------------------------------

/// The learner's tasks for the home page: things to do first, then a few
/// recent results.
class TasksSection extends StatelessWidget {
  final List<Map<String, dynamic>> tasks;

  /// Called on coming back from a task, so the list can refresh.
  final VoidCallback? onChanged;

  const TasksSection({super.key, required this.tasks, this.onChanged});

  static const _done = {'submitted', 'missed', 'time_up'};

  @override
  Widget build(BuildContext context) {
    final todo = [
      for (final t in tasks)
        if (!_done.contains(t['state'])) t,
    ];
    final finished = [
      for (final t in tasks)
        if (_done.contains(t['state'])) t,
    ].take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Ace.amber,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                todo.isEmpty ? '✓' : '${todo.length}',
                style: const TextStyle(
                  color: Ace.navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                todo.isEmpty ? 'All tasks done' : 'Set by your teacher',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final t in [...todo, ...finished])
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _TaskTile(task: t, onChanged: onChanged),
          ),
      ],
    );
  }
}

class _TaskTile extends StatelessWidget {
  final Map<String, dynamic> task;
  final VoidCallback? onChanged;

  const _TaskTile({required this.task, this.onChanged});

  @override
  Widget build(BuildContext context) {
    final subject = task['subject'] as String? ?? '';
    final color = Ace.subject(subject);
    final state = task['state'] as String?;
    final due = parseTime(task['due_at']);
    final opens = parseTime(task['opens_at']);
    final deadline = parseTime(task['deadline_at']);
    final limit = (task['time_limit'] as num?)?.toInt();
    final score = task['score'] as Map?;

    final (String label, Color fg, Color bg) = switch (state) {
      'in_progress' => ('In progress', Ace.maths, Ace.mathsSoft),
      'late' => ('Overdue', Ace.bad, Ace.badSoft),
      'upcoming' => ('Coming up', Ace.inkSoft, Ace.line),
      'missed' => ('Missed', Ace.bad, Ace.badSoft),
      'submitted' when task['released'] == true => (
        'Results ready',
        Ace.good,
        Ace.goodSoft,
      ),
      'submitted' || 'time_up' => ('Handed in', Ace.good, Ace.goodSoft),
      _ => ('To do', Ace.warn, Ace.warnSoft),
    };

    final String timing = switch (state) {
      'in_progress' when deadline != null =>
        'Time left: ${countdown(deadline.difference(DateTime.now()))}',
      'in_progress' => 'Carry on where you left off',
      'upcoming' when opens != null => 'Opens ${when(opens)}',
      'submitted' when score != null =>
        'Score ${marks(score['awarded'])}/${marks(score['max'])}'
            '${((score['pending'] as num?) ?? 0) > 0 ? ' so far' : ''}',
      'submitted' || 'time_up' =>
        'Handed in ${when(parseTime(task['submitted_at']) ?? DateTime.now())}',
      'missed' => due == null ? 'Closed' : 'Was due ${when(due)}',
      _ when due != null => 'Due ${when(due)} · ${relative(due)}',
      _ => 'No due date',
    };

    final action = switch (state) {
      'in_progress' => 'Continue',
      'open' || 'late' => 'Start',
      'submitted' => task['released'] == true ? 'See results' : 'View',
      _ => null,
    };

    return AceCard(
      padding: const EdgeInsets.all(16),
      onTap: state == 'upcoming'
          ? null
          : () async {
              await context.push('/t/${task['id']}');
              onChanged?.call();
            },
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Ace.subjectSoft(subject),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.assignment_rounded, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      task['title'] as String? ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    AceChip(label, color: fg, background: bg),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    '${task['stage']} $subject',
                    '${task['questions']} questions',
                    if (limit != null) minutes(limit),
                  ].join(' · '),
                  style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  timing,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: state == 'late' ? Ace.bad : Ace.ink,
                  ),
                ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 12),
            Text(
              action,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ],
      ),
    );
  }
}
