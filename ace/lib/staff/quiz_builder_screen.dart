import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/api.dart';
import '../data/options.dart';
import '../theme.dart';
import '../widgets/math_text.dart';
import 'assign_dialog.dart';
import 'classes.dart';
import 'question_preview.dart';
import 'staff_ui.dart';

/// Build a quiz from the question bank: choose the topics the class has
/// covered, browse matching questions, add them, then save and assign.
class QuizBuilderScreen extends StatefulWidget {
  final String? quizId;
  final String? channelId;
  final String? classId;

  const QuizBuilderScreen({
    super.key,
    this.quizId,
    this.channelId,
    this.classId,
  });

  @override
  State<QuizBuilderScreen> createState() => _QuizBuilderScreenState();
}

class _QuizBuilderScreenState extends State<QuizBuilderScreen> {
  // Quiz being built.
  late String? _quizId = widget.quizId;
  final _title = TextEditingController();
  final _instructions = TextEditingController();
  final List<Map<String, dynamic>> _items = [];
  bool _dirty = false;
  bool _saving = false;

  // Filters.
  String? _channel;
  late String? _classId = widget.classId;
  List<Map<String, dynamic>> _classes = const [];
  List<Map<String, dynamic>> _topics = const [];
  final Set<String> _selected = {}; // whole topics
  final Set<String> _subs = {}; // subtopics of topics narrowed to some
  Set<String> _covered = {};
  final Set<String> _kinds = {};
  String _source = 'all';
  bool _hideAssigned = false;
  final _search = TextEditingController();
  Timer? _debounce;

  // Results.
  List<Map<String, dynamic>> _results = const [];
  int _total = 0;
  bool _loadingResults = false;
  bool _loadingMore = false;
  int _requestNo = 0;

  bool _booting = true;
  String? _bootError;
  int _tab = 0; // narrow layouts: 0 topics, 1 questions, 2 quiz

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    _search.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      await StaffSession.ensure();
      final channels = staffChannels();
      _classes = await AceApi.instance.classes();
      if (_quizId != null) {
        final q = await AceApi.instance.quiz(_quizId!);
        _title.text = q['title'] as String? ?? '';
        _instructions.text = q['instructions'] as String? ?? '';
        _channel = q['channel_id'] as String?;
        _items.addAll([
          for (final i in (q['items'] as List? ?? const []))
            Map<String, dynamic>.from(i as Map),
        ]);
      }
      _channel ??= widget.channelId;
      if (_channel == null && _classId != null) {
        _channel =
            _classes.firstWhere(
                  (c) => c['id'] == _classId,
                  orElse: () => const {},
                )['channel_id']
                as String?;
      }
      if (_channel == null && channels.isNotEmpty) {
        _channel = channels.first['id'] as String;
      }
      // Default to the teacher's own class in this subject.
      if (_classId == null) {
        for (final c in _classes) {
          if (c['channel_id'] == _channel && c['is_mine'] == true) {
            _classId = c['id'] as String;
            break;
          }
        }
      }
      if (_channel != null) await _loadTopics();
    } catch (e) {
      _bootError = AceApi.message(e);
    }
    if (mounted) setState(() => _booting = false);
    if (_channel != null) _query();
  }

  Future<void> _loadTopics() async {
    _topics = await AceApi.instance.bankTopics(_channel!);
    _selected.clear();
    _subs.clear();
    _covered = {};
    if (_classId != null) {
      final cls = _classes.where((c) => c['id'] == _classId);
      if (cls.isNotEmpty && cls.first['channel_id'] == _channel) {
        final detail = await AceApi.instance.classDetail(_classId!);
        _covered = {
          for (final t in (detail['covered'] as List? ?? const [])) '$t',
        };
        _selected.addAll(_covered);
      }
    }
  }

  Future<void> _changeChannel(String id) async {
    if (id == _channel) return;
    if (_items.isNotEmpty) {
      final ok = await confirmAction(
        context,
        title: 'Change subject?',
        body:
            'A quiz uses questions from one subject. The ${_items.length} '
            'question(s) you added will be removed.',
        action: 'Change subject',
      );
      if (!ok) return;
    }
    setState(() {
      _channel = id;
      _items.clear();
      _dirty = true;
      if (_classId != null &&
          _classes.firstWhere((c) => c['id'] == _classId)['channel_id'] != id) {
        _classId = null;
      }
    });
    try {
      await _loadTopics();
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
    if (mounted) setState(() {});
    _query();
  }

  Future<void> _changeClass(String? id) async {
    setState(() => _classId = id);
    try {
      _selected.clear();
      _subs.clear();
      _covered = {};
      if (id != null) {
        final detail = await AceApi.instance.classDetail(id);
        _covered = {
          for (final t in (detail['covered'] as List? ?? const [])) '$t',
        };
        _selected.addAll(_covered);
      }
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
    if (mounted) setState(() {});
    _query();
  }

  Future<void> _saveCovered() async {
    if (_classId == null) return;
    try {
      final n = await AceApi.instance.setClassTopics(
        _classId!,
        _selected.toList(),
      );
      setState(() => _covered = {..._selected});
      if (mounted) {
        showMessage(
          context,
          'Saved: $n topic${n == 1 ? '' : 's'} covered by ${_className()}.',
        );
      }
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
  }

  String _className() =>
      _classes.firstWhere(
            (c) => c['id'] == _classId,
            orElse: () => const {'name': 'this class'},
          )['name']
          as String;

  void _queryLater() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _query);
  }

  Future<void> _query({bool more = false}) async {
    if (_channel == null) return;
    final no = ++_requestNo;
    setState(() => more ? _loadingMore = true : _loadingResults = true);
    try {
      final r = await AceApi.instance.questionBank(
        channelId: _channel!,
        topics: _selected.isEmpty && _subs.isEmpty ? null : _selected.toList(),
        subtopics: _subs.isEmpty ? null : _subs.toList(),
        kinds: _kinds.isEmpty ? null : _kinds.toList(),
        source: _source,
        search: _search.text.trim().isEmpty ? null : _search.text.trim(),
        classId: _classId,
        hideAssigned: _hideAssigned,
        offset: more ? _results.length : 0,
      );
      if (no != _requestNo || !mounted) return;
      final items = [
        for (final i in (r['items'] as List? ?? const []))
          Map<String, dynamic>.from(i as Map),
      ];
      setState(() {
        _results = more ? [..._results, ...items] : items;
        _total = (r['total'] as num?)?.toInt() ?? _results.length;
      });
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    } finally {
      if (no == _requestNo && mounted) {
        setState(() => _loadingResults = _loadingMore = false);
      }
    }
  }

  bool _inQuiz(String id) => _items.any((i) => i['id'] == id);

  static List<String> _subIds(Map<String, dynamic> topic) => [
    for (final s in (topic['subtopics'] as List? ?? const []))
      (s as Map)['id'] as String,
  ];

  Map<String, dynamic>? _topic(String id) =>
      _topics.where((t) => t['id'] == id).firstOrNull;

  /// Select or clear whole topics (dropping any narrowing to subtopics).
  void _setTopics(Iterable<String> ids, bool on) {
    setState(() {
      for (final id in ids) {
        final t = _topic(id);
        if (t != null) _subs.removeAll(_subIds(t));
        on ? _selected.add(id) : _selected.remove(id);
      }
    });
    _queryLater();
  }

  /// Tick or untick one subtopic. Ticking every subtopic of a topic selects
  /// the whole topic; unticking one from a whole topic narrows it.
  void _toggleSub(Map<String, dynamic> topic, String subId) {
    final tid = topic['id'] as String;
    final all = _subIds(topic);
    setState(() {
      if (_selected.contains(tid)) {
        _selected.remove(tid);
        _subs.addAll(all.where((s) => s != subId));
      } else if (_subs.contains(subId)) {
        _subs.remove(subId);
      } else {
        _subs.add(subId);
        if (all.every(_subs.contains)) {
          _subs.removeAll(all);
          _selected.add(tid);
        }
      }
    });
    _queryLater();
  }

  String _scopeText() {
    if (_selected.isEmpty && _subs.isEmpty) {
      return 'All topics. Tick topics or subtopics to narrow the bank.';
    }
    final narrowed = {
      for (final t in _topics)
        if (_subIds(t).any(_subs.contains)) t['id'],
    }.length;
    final n = _selected.length + narrowed;
    return '$n topic${n == 1 ? '' : 's'} selected'
        '${narrowed == 0 ? '' : ', ${narrowed == n ? (n == 1 ? 'narrowed' : 'all narrowed') : '$narrowed narrowed'} to subtopics'}.';
  }

  void _toggle(Map<String, dynamic> q) => setState(() {
    final id = q['id'] as String;
    if (_inQuiz(id)) {
      _items.removeWhere((i) => i['id'] == id);
    } else {
      if (_items.length >= 100) {
        showMessage(context, 'A quiz can hold up to 100 questions.');
        return;
      }
      _items.add(q);
    }
    _dirty = true;
  });

  void _addAllShown() => setState(() {
    for (final q in _results) {
      if (_items.length >= 100) break;
      if (!_inQuiz(q['id'] as String)) _items.add(q);
    }
    _dirty = true;
  });

  int get _marks =>
      _items.fold(0, (s, i) => s + ((i['max_marks'] as num?)?.toInt() ?? 0));

  Future<String?> _save({bool quiet = false}) async {
    if (_title.text.trim().isEmpty) {
      showMessage(context, 'Give the quiz a title first.');
      return null;
    }
    if (_items.isEmpty) {
      showMessage(context, 'Add at least one question first.');
      return null;
    }
    setState(() => _saving = true);
    try {
      final id = await AceApi.instance.saveQuiz(
        id: _quizId,
        channelId: _channel!,
        title: _title.text.trim(),
        instructions: _instructions.text.trim(),
        questionIds: [for (final i in _items) i['id'] as String],
      );
      setState(() {
        _quizId = id;
        _dirty = false;
      });
      if (!quiet && mounted) showMessage(context, 'Quiz saved.');
      return id;
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
      return null;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _assign() async {
    final id = (_dirty || _quizId == null) ? await _save(quiet: true) : _quizId;
    if (id == null || !mounted) return;
    final assignment = await showAssignDialog(
      context,
      quizId: id,
      quizTitle: _title.text.trim(),
      questionCount: _items.length,
      maxMarks: _marks,
      classId: _classId,
    );
    if (assignment != null && mounted) {
      showMessage(context, 'Assigned. Students can see it on their home page.');
      context.go('/staff/assignments/$assignment');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final threeColumns = width >= 1280;
    return StaffShell(
      current: '/staff/assignments',
      title: _quizId == null ? 'New quiz' : 'Edit quiz',
      subtitle: 'Pick the topics your class has covered, then add questions.',
      scroll: false,
      dense: true,
      actions: [
        if (width < 600)
          IconButton.outlined(
            tooltip: 'All quizzes',
            onPressed: () => context.go('/staff/assignments?tab=quizzes'),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
          )
        else
          OutlinedButton.icon(
            onPressed: () => context.go('/staff/assignments?tab=quizzes'),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('All quizzes'),
          ),
        OutlinedButton.icon(
          onPressed: _saving || _booting ? null : () => _save(),
          icon: Icon(
            _dirty || _quizId == null
                ? Icons.save_rounded
                : Icons.check_rounded,
            size: 18,
          ),
          label: Text(
            _saving
                ? 'Saving…'
                : (_dirty || _quizId == null ? 'Save quiz' : 'Saved'),
          ),
        ),
        FilledButton.icon(
          onPressed: _saving || _booting || _items.isEmpty ? null : _assign,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Assign'),
        ),
      ],
      child: _booting
          ? const Center(child: CircularProgressIndicator(color: Ace.amber))
          : _bootError != null
          ? Panel(child: Text(_bootError!))
          : _channel == null
          ? const Panel(
              child: Text(
                'Your school has no subjects yet, so there is no question bank '
                'to build from.',
              ),
            )
          : threeColumns
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 300, child: _filtersPanel()),
                const SizedBox(width: 16),
                Expanded(child: _resultsPanel()),
                const SizedBox(width: 16),
                SizedBox(width: 360, child: _quizPanel()),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: 0,
                      icon: const Icon(Icons.account_tree_rounded, size: 18),
                      label: Text(
                        _selected.isEmpty && _subs.isEmpty
                            ? 'Topics'
                            : 'Topics (${_selected.length + _subs.length})',
                      ),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: const Icon(Icons.search_rounded, size: 18),
                      label: Text('Bank ($_total)'),
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: const Icon(Icons.assignment_rounded, size: 18),
                      label: Text('Quiz (${_items.length})'),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() => _tab = s.first),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: [_filtersPanel(), _resultsPanel(), _quizPanel()],
                  ),
                ),
              ],
            ),
    );
  }

  // Topics and filters ----------------------------------------------------

  Widget _filtersPanel() {
    final channels = staffChannels();
    final current = channels.firstWhere(
      (c) => c['id'] == _channel,
      orElse: () => const {},
    );
    final subject = current['subject'] as String? ?? '';
    final classes = [
      for (final c in _classes)
        if (c['channel_id'] == _channel) c,
    ];
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final t in _topics) {
      final key = t['prerequisite'] == true
          ? 'prereq'
          : (t['papers'] as List? ?? const []).join(',');
      groups.putIfAbsent(key, () => []).add(t);
    }
    final coveredChanged =
        _classId != null &&
        (_selected.length != _covered.length ||
            !_selected.containsAll(_covered));
    return _Card(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _channel,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Subject',
              isDense: true,
            ),
            items: [
              for (final c in channels)
                DropdownMenuItem(
                  value: c['id'] as String,
                  child: Text(channelLabel(c)),
                ),
            ],
            onChanged: (v) => v == null ? null : _changeChannel(v),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            key: ValueKey('class-$_channel'),
            initialValue: classes.any((c) => c['id'] == _classId)
                ? _classId
                : null,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'For class (optional)',
              isDense: true,
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('No class')),
              for (final c in classes)
                DropdownMenuItem(
                  value: c['id'] as String,
                  child: Text(c['name'] as String),
                ),
            ],
            onChanged: _changeClass,
          ),
          if (_classId != null) ...[
            const SizedBox(height: 8),
            Text(
              _covered.isEmpty
                  ? 'No topics marked as covered for ${_className()} yet. '
                        'Tick the topics they have done and save them.'
                  : 'Starting from the ${_covered.length} topic'
                        '${_covered.length == 1 ? '' : 's'} '
                        '${_className()} has covered.',
              style: const TextStyle(color: Ace.inkSoft, fontSize: 12.5),
            ),
            if (coveredChanged)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _saveCovered,
                  icon: const Icon(Icons.bookmark_added_rounded, size: 18),
                  label: Text('Save as covered by ${_className()}'),
                ),
              ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Course content',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              if (_selected.isNotEmpty || _subs.isNotEmpty)
                TextButton(
                  onPressed: () {
                    setState(() {
                      _selected.clear();
                      _subs.clear();
                    });
                    _query();
                  },
                  child: const Text('Clear'),
                ),
            ],
          ),
          Text(
            _scopeText(),
            style: const TextStyle(color: Ace.inkSoft, fontSize: 12.5),
          ),
          const SizedBox(height: 6),
          for (final e in groups.entries)
            _TopicGroup(
              title: _groupLabel(e.key, subject),
              topics: e.value,
              selected: _selected,
              subs: _subs,
              covered: _covered,
              initiallyExpanded:
                  groups.length <= 2 ||
                  e.value.any(
                    (t) =>
                        _selected.contains(t['id']) ||
                        _subIds(t).any(_subs.contains),
                  ),
              onChanged: _setTopics,
              onSub: _toggleSub,
            ),
        ],
      ),
    );
  }

  static String _groupLabel(String key, String subject) {
    if (key == 'prereq') return 'AS prerequisites';
    if (subject == 'Mathematics') {
      return switch (key) {
        '1' => 'Paper 1 · Pure Mathematics 1',
        '2' => 'Paper 2 · Pure Mathematics 2',
        '3' => 'Paper 3 · Pure Mathematics 3',
        '4' => 'Paper 4 · Mechanics',
        '5' => 'Paper 5 · Probability & Statistics 1',
        '6' => 'Paper 6 · Probability & Statistics 2',
        _ => 'Paper $key',
      };
    }
    if (subject == 'Physics') {
      return switch (key) {
        '1,2' => 'AS topics · Papers 1 and 2',
        '4' => 'A Level topics · Paper 4',
        '3' => 'Practical skills · Paper 3',
        '5' => 'Planning and analysis · Paper 5',
        _ => 'Papers ${key.replaceAll(',', ' and ')}',
      };
    }
    return key.isEmpty
        ? 'Other topics'
        : 'Paper ${key.replaceAll(',', ' and ')}';
  }

  // Question bank ---------------------------------------------------------

  Widget _resultsPanel() {
    const kinds = [
      ('multiple_choice', 'Multiple choice'),
      ('numeric', 'Numeric'),
      ('constructed_response', 'Written'),
    ];
    final canAddAll = _results.any((q) => !_inQuiz(q['id'] as String));
    final compact = MediaQuery.sizeOf(context).width < 1280;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => _queryLater(),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: 'Search question text or topic',
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _search.clear();
                        _query();
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final (id, label) in kinds)
                FilterChip(
                  label: Text(label),
                  selected: _kinds.contains(id),
                  onSelected: (on) {
                    setState(() => on ? _kinds.add(id) : _kinds.remove(id));
                    _query();
                  },
                ),
              PopupMenuButton<String>(
                tooltip: 'Source',
                initialValue: _source,
                onSelected: (v) {
                  setState(() => _source = v);
                  _query();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'all', child: Text('All sources')),
                  PopupMenuItem(
                    value: 'original',
                    child: Text('ACE originals'),
                  ),
                  PopupMenuItem(
                    value: 'past_paper',
                    child: Text('Past papers'),
                  ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.source_rounded, size: 16),
                  label: Text(switch (_source) {
                    'original' => 'ACE originals',
                    'past_paper' => 'Past papers',
                    _ => 'All sources',
                  }),
                ),
              ),
              FilterChip(
                label: Text(
                  _classId == null
                      ? 'Hide already assigned'
                      : 'Hide ones ${_className()} has had',
                ),
                selected: _hideAssigned,
                onSelected: (on) {
                  setState(() => _hideAssigned = on);
                  _query();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  _loadingResults
                      ? 'Searching…'
                      : '$_total question${_total == 1 ? '' : 's'} match',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              TextButton.icon(
                onPressed: canAddAll ? _addAllShown : null,
                icon: const Icon(Icons.playlist_add_rounded, size: 18),
                label: Text(
                  _results.length < _total
                      ? 'Add the ${_results.length} shown'
                      : 'Add all',
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final empty = _results.isEmpty && !_loadingResults;
    final emptyView = _EmptyBank(
      filtered:
          _selected.isNotEmpty ||
          _subs.isNotEmpty ||
          _kinds.isNotEmpty ||
          _search.text.isNotEmpty ||
          _hideAssigned ||
          _source != 'all',
    );
    // On narrower screens the filters scroll away with the list, so the
    // questions get the room.
    final lead = compact ? 1 : 0;
    final list = ListView.separated(
      padding: const EdgeInsets.only(bottom: 6),
      itemCount:
          lead +
          (empty ? 1 : _results.length + (_results.length < _total ? 1 : 0)),
      separatorBuilder: (_, i) => i < lead
          ? const Divider(height: 1, color: Ace.line)
          : const Divider(
              height: 1,
              color: Ace.line,
              indent: 16,
              endIndent: 16,
            ),
      itemBuilder: (context, i) {
        if (i < lead) return header;
        i -= lead;
        if (empty) return emptyView;
        if (i == _results.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: OutlinedButton(
                onPressed: _loadingMore ? null : () => _query(more: true),
                child: Text(
                  _loadingMore
                      ? 'Loading…'
                      : 'Show more (${_total - _results.length} left)',
                ),
              ),
            ),
          );
        }
        final q = _results[i];
        final added = _inQuiz(q['id'] as String);
        return _BankRow(
          q: q,
          added: added,
          classLabel: _classId == null ? null : _className(),
          onToggle: () => _toggle(q),
          onPreview: () => showQuestionPreview(
            context,
            questionId: q['id'] as String,
            inQuiz: added,
            onToggle: () => _toggle(q),
          ),
        );
      },
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) ...[header, const Divider(height: 1, color: Ace.line)],
          Expanded(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: _loadingResults ? 0.5 : 1,
              child: empty && !compact ? emptyView : list,
            ),
          ),
        ],
      ),
    );
  }

  // The quiz ---------------------------------------------------------------

  Widget _quizPanel() {
    final compact = MediaQuery.sizeOf(context).width < 1280;
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            maxLength: 120,
            onChanged: (_) => setState(() => _dirty = true),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            decoration: const InputDecoration(
              labelText: 'Quiz title',
              hintText: 'e.g. Quadratics check',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _instructions,
            maxLength: 2000,
            minLines: 1,
            maxLines: 4,
            onChanged: (_) => setState(() => _dirty = true),
            decoration: const InputDecoration(
              labelText: 'Instructions for students (optional)',
              hintText: 'e.g. Show all your working.',
              counterText: '',
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Ace.navy,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.assignment_rounded,
                  color: Ace.amber,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_items.length} question${_items.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$_marks marks',
                  style: const TextStyle(
                    color: Ace.amber,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!compact) header,
          Expanded(
            child: _items.isEmpty
                ? ListView(
                    children: [
                      if (compact) header,
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 40,
                              color: Ace.line,
                            ),
                            SizedBox(height: 10),
                            Text(
                              'Questions you add from the bank appear here. '
                              'Drag them to change the order.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Ace.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                : ReorderableListView.builder(
                    header: compact ? header : null,
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
                    buildDefaultDragHandles: false,
                    itemCount: _items.length,
                    onReorder: (from, to) => setState(() {
                      if (to > from) to -= 1;
                      _items.insert(to, _items.removeAt(from));
                      _dirty = true;
                    }),
                    itemBuilder: (context, i) {
                      final q = _items[i];
                      return _QuizItem(
                        key: ValueKey(q['id']),
                        index: i,
                        q: q,
                        onRemove: () => _toggle(q),
                        onPreview: () => showQuestionPreview(
                          context,
                          questionId: q['id'] as String,
                          inQuiz: true,
                          onToggle: () => _toggle(q),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE4E8F1)),
      ),
      child: child,
    );
  }
}

class _TopicGroup extends StatelessWidget {
  final String title;
  final List<Map<String, dynamic>> topics;
  final Set<String> selected;
  final Set<String> subs;
  final Set<String> covered;
  final bool initiallyExpanded;
  final void Function(Iterable<String> ids, bool on) onChanged;
  final void Function(Map<String, dynamic> topic, String subId) onSub;

  const _TopicGroup({
    required this.title,
    required this.topics,
    required this.selected,
    required this.subs,
    required this.covered,
    required this.initiallyExpanded,
    required this.onChanged,
    required this.onSub,
  });

  static List<Map<String, dynamic>> _subtopics(Map<String, dynamic> t) => [
    for (final s in (t['subtopics'] as List? ?? const []))
      Map<String, dynamic>.from(s as Map),
  ];

  /// true: whole topic; null: narrowed to some subtopics; false: not picked.
  bool? _state(Map<String, dynamic> t) {
    if (selected.contains(t['id'])) return true;
    return _subtopics(t).any((s) => subs.contains(s['id'])) ? null : false;
  }

  @override
  Widget build(BuildContext context) {
    final ids = [for (final t in topics) t['id'] as String];
    final n = ids.where(selected.contains).length;
    final partial = topics.any((t) => _state(t) == null);
    final total = topics.fold<int>(
      0,
      (s, t) => s + ((t['questions'] as num?)?.toInt() ?? 0),
    );
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: PageStorageKey('group-$title'),
        initiallyExpanded: initiallyExpanded,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(left: 12),
        leading: Checkbox(
          tristate: true,
          value: n == ids.length ? true : (n == 0 && !partial ? false : null),
          onChanged: (_) => onChanged(ids, n != ids.length),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          '${topics.length} topics · $total questions',
          style: const TextStyle(fontSize: 12, color: Ace.inkSoft),
        ),
        children: [
          for (final t in topics)
            _subtopics(t).isEmpty
                ? _topicRow(t, null)
                : ExpansionTile(
                    key: PageStorageKey('topic-${t['id']}'),
                    initiallyExpanded: _state(t) == null,
                    tilePadding: EdgeInsets.zero,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    minTileHeight: 0,
                    childrenPadding: const EdgeInsets.only(left: 30),
                    title: _topicRow(t, _subtopics(t).length),
                    children: [
                      for (final sub in _subtopics(t)) _subRow(t, sub),
                    ],
                  ),
        ],
      ),
    );
  }

  Widget _topicRow(Map<String, dynamic> t, int? subCount) {
    final state = _state(t);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: subCount == null
          ? () => onChanged([t['id'] as String], state != true)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Checkbox(
              visualDensity: VisualDensity.compact,
              tristate: true,
              value: state,
              onChanged: (_) => onChanged([t['id'] as String], state != true),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${t['ref']}  ',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Ace.navy,
                      ),
                    ),
                    TextSpan(text: t['title'] as String? ?? ''),
                    if (subCount != null)
                      TextSpan(
                        text: '  · $subCount subtopics',
                        style: const TextStyle(
                          color: Ace.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            if (covered.contains(t['id']))
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Tooltip(
                  message: 'Covered by this class',
                  child: Icon(
                    Icons.check_circle_rounded,
                    size: 15,
                    color: Ace.good,
                  ),
                ),
              ),
            const SizedBox(width: 6),
            _Count(t['questions']),
          ],
        ),
      ),
    );
  }

  Widget _subRow(Map<String, dynamic> t, Map<String, dynamic> sub) {
    final on = selected.contains(t['id']) || subs.contains(sub['id']);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onSub(t, sub['id'] as String),
      child: Row(
        children: [
          Checkbox(
            visualDensity: VisualDensity.compact,
            value: on,
            onChanged: (_) => onSub(t, sub['id'] as String),
          ),
          Expanded(
            child: Text(
              sub['title'] as String? ?? '',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          const SizedBox(width: 6),
          _Count(sub['questions']),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  final Object? n;

  const _Count(this.n);

  @override
  Widget build(BuildContext context) {
    final v = (n as num?)?.toInt() ?? 0;
    return Text(
      '$v',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: v == 0 ? Ace.line : Ace.inkSoft,
      ),
    );
  }
}

class _BankRow extends StatelessWidget {
  final Map<String, dynamic> q;
  final bool added;
  final String? classLabel;
  final VoidCallback onToggle;
  final VoidCallback onPreview;

  const _BankRow({
    required this.q,
    required this.added,
    required this.classLabel,
    required this.onToggle,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    final count = (q['assigned_count'] as num?)?.toInt() ?? 0;
    final toClass = q['assigned_to_class'] == true;
    return InkWell(
      onTap: onPreview,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Tooltip(
              message: added ? 'Remove from quiz' : 'Add to quiz',
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                child: added
                    ? IconButton.filled(
                        key: const ValueKey('on'),
                        style: IconButton.styleFrom(backgroundColor: Ace.good),
                        onPressed: onToggle,
                        icon: const Icon(Icons.check_rounded),
                      )
                    : IconButton.filled(
                        key: const ValueKey('off'),
                        style: IconButton.styleFrom(backgroundColor: Ace.navy),
                        onPressed: onToggle,
                        icon: const Icon(Icons.add_rounded),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MathText(
                    excerpt(q['prompt'] as String? ?? ''),
                    style: const TextStyle(fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (q['topic_ref'] != null)
                        Tag(
                          '${q['topic_ref']} '
                          '${q['subtopic_title'] ?? q['topic_title'] ?? ''}',
                          color: Ace.navy,
                        ),
                      if (q['paper'] != null) Tag('Paper ${q['paper']}'),
                      Tag(
                        kindLabel(q['kind'] as String?),
                        icon: kindIcon(q['kind'] as String?),
                      ),
                      Tag(
                        '${q['max_marks']} mark${q['max_marks'] == 1 ? '' : 's'}',
                        color: Ace.warn,
                      ),
                      if (q['difficulty'] != null) Tag('${q['difficulty']}'),
                      if (q['is_past_paper'] == true)
                        const Tag('Past paper', color: Ace.physics),
                      if (q['school_private'] == true)
                        const Tag('Your school', color: Ace.maths),
                      if (q['review_status'] != 'published')
                        Tag(
                          '${q['review_status']}'.replaceAll('_', ' '),
                          color: Ace.bad,
                        ),
                      if (toClass)
                        Tag(
                          'Already set for $classLabel',
                          icon: Icons.history_rounded,
                          color: Ace.warn,
                          background: Ace.warnSoft,
                        )
                      else if (count > 0)
                        Tag(
                          'Used in $count assignment${count == 1 ? '' : 's'}',
                          icon: Icons.history_rounded,
                        )
                      else
                        const Tag('Not yet assigned', color: Ace.good),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuizItem extends StatelessWidget {
  final int index;
  final Map<String, dynamic> q;
  final VoidCallback onRemove;
  final VoidCallback onPreview;

  const _QuizItem({
    super.key,
    required this.index,
    required this.q,
    required this.onRemove,
    required this.onPreview,
  });

  @override
  Widget build(BuildContext context) {
    final unusable = q['usable'] == false;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: unusable ? Ace.badSoft : Ace.paper,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPreview,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: Ace.inkSoft,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                CircleAvatar(
                  radius: 13,
                  backgroundColor: Ace.navy,
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MathText(
                        excerpt(q['prompt'] as String? ?? '', 90),
                        style: const TextStyle(fontSize: 13.5, height: 1.35),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (q['topic_ref'] != null) q['topic_ref'],
                          kindLabel(q['kind'] as String?),
                          '${q['max_marks']} marks',
                          if (unusable) 'no longer available',
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 12,
                          color: unusable ? Ace.bad : Ace.inkSoft,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove',
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyBank extends StatelessWidget {
  final bool filtered;

  const _EmptyBank({required this.filtered});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded, size: 44, color: Ace.line),
            const SizedBox(height: 12),
            Text(
              filtered
                  ? 'No questions match these filters.'
                  : 'The bank has no questions for this subject yet.',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              filtered
                  ? 'Tick more topics, or clear the search and filters.'
                  : 'New questions appear here as soon as they are approved.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Ace.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}
