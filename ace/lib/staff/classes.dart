import 'package:flutter/material.dart';

import '../data/api.dart';
import '../theme.dart';
import 'staff_ui.dart';

/// The school's subjects (channels) from the staff session, for pickers.
List<Map<String, dynamic>> staffChannels() => [
  for (final c in (StaffSession.info.value?['channels'] as List? ?? const []))
    Map<String, dynamic>.from(c as Map),
];

String channelLabel(Map<String, dynamic> c) => '${c['stage']} ${c['subject']}';

/// Classes: a name, a subject and a list of students. Assignments can be set
/// for a class, and the quiz builder starts from the topics it has covered.
class ClassesTab extends StatefulWidget {
  const ClassesTab({super.key});

  @override
  State<ClassesTab> createState() => _ClassesTabState();
}

class _ClassesTabState extends State<ClassesTab> {
  late Future<List<Map<String, dynamic>>> _classes = AceApi.instance.classes();

  void _reload() => setState(() => _classes = AceApi.instance.classes());

  Future<void> _edit([Map<String, dynamic>? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ClassEditorDialog(classId: existing?['id'] as String?),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(Map<String, dynamic> c) async {
    final ok = await confirmAction(
      context,
      title: 'Delete ${c['name']}?',
      body:
          'The class and its list of covered topics are removed. Students keep '
          'their work, and assignments already set stay as they are.',
      action: 'Delete class',
      danger: true,
    );
    if (!ok) return;
    try {
      await AceApi.instance.deleteClass(c['id'] as String);
      _reload();
    } catch (e) {
      if (mounted) showMessage(context, AceApi.message(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StaffAsync<List<Map<String, dynamic>>>(
      future: _classes,
      onRetry: _reload,
      builder: (classes) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Group students into classes to set work for all of them '
                    'at once and keep track of the topics they have covered.',
                    style: TextStyle(color: Ace.inkSoft),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New class'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (classes.isEmpty)
              const Panel(
                child: Text(
                  'No classes yet. Create one, add its students, and you can '
                  'assign quizzes to the whole class.',
                  style: TextStyle(color: Ace.inkSoft),
                ),
              )
            else
              TileGrid(
                minWidth: 280,
                children: [
                  for (final c in classes)
                    _ClassCard(
                      data: c,
                      onEdit: () => _edit(c),
                      onDelete: () => _delete(c),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ClassCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ClassCard({
    required this.data,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final subject = data['subject'] as String? ?? '';
    final students = (data['students'] as num?)?.toInt() ?? 0;
    final covered = (data['covered'] as num?)?.toInt() ?? 0;
    return Panel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Ace.subjectSoft(subject),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.groups_rounded, color: Ace.subject(subject)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data['name'] as String? ?? '',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${data['stage']} $subject'
                      '${data['teacher'] == null ? '' : ' · ${data['teacher']}'}',
                      style: const TextStyle(color: Ace.inkSoft, fontSize: 13),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Class actions',
                onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit class')),
                  PopupMenuItem(value: 'delete', child: Text('Delete class')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              Tag(
                '$students student${students == 1 ? '' : 's'}',
                icon: Icons.person_rounded,
                color: Ace.navy,
              ),
              Tag(
                '$covered topic${covered == 1 ? '' : 's'} covered',
                icon: Icons.check_circle_rounded,
                color: covered == 0 ? Ace.inkSoft : Ace.good,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded, size: 16),
              label: const Text('Edit students'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Create or edit a class: name, subject and students.
class ClassEditorDialog extends StatefulWidget {
  final String? classId;

  const ClassEditorDialog({super.key, this.classId});

  @override
  State<ClassEditorDialog> createState() => _ClassEditorDialogState();
}

class _ClassEditorDialogState extends State<ClassEditorDialog> {
  final _name = TextEditingController();
  final _search = TextEditingController();
  String? _channel;
  final Set<String> _members = {};
  List<Map<String, dynamic>> _students = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await StaffSession.ensure();
      final people = await AceApi.instance.schoolPeople();
      _students = [
        for (final p in people)
          if (p['role'] == 'student') p,
      ];
      if (widget.classId != null) {
        final c = await AceApi.instance.classDetail(widget.classId!);
        _name.text = c['name'] as String? ?? '';
        _channel = c['channel_id'] as String?;
        for (final m in (c['members'] as List? ?? const [])) {
          _members.add((m as Map)['user_id'] as String);
        }
      } else {
        final channels = staffChannels();
        if (channels.isNotEmpty) _channel = channels.first['id'] as String;
      }
    } catch (e) {
      _error = AceApi.message(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(
        () => _error = 'Give the class a name, e.g. "AS Maths – Set 1".',
      );
      return;
    }
    if (_channel == null) {
      setState(() => _error = 'Choose the subject this class studies.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AceApi.instance.saveClass(
        id: widget.classId,
        name: name,
        channelId: _channel!,
        members: _members.toList(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        _saving = false;
        _error = AceApi.message(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.text.trim().toLowerCase();
    final shown = [
      for (final s in _students)
        if (q.isEmpty || '${s['name']}'.toLowerCase().contains(q)) s,
    ];
    final channels = staffChannels();
    return AlertDialog(
      title: Text(widget.classId == null ? 'New class' : 'Edit class'),
      content: SizedBox(
        width: 480,
        height: 520,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: Ace.amber))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _name,
                    maxLength: 80,
                    decoration: const InputDecoration(
                      labelText: 'Class name',
                      hintText: 'e.g. AS Maths – Set 1',
                    ),
                  ),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    initialValue: _channel,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [
                      for (final c in channels)
                        DropdownMenuItem(
                          value: c['id'] as String,
                          child: Text(channelLabel(c)),
                        ),
                    ],
                    onChanged: (v) => setState(() => _channel = v),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Text(
                        'Students (${_members.length} chosen)',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: shown.isEmpty
                            ? null
                            : () => setState(() {
                                final ids = {
                                  for (final s in shown) s['user_id'] as String,
                                };
                                if (_members.containsAll(ids)) {
                                  _members.removeAll(ids);
                                } else {
                                  _members.addAll(ids);
                                }
                              }),
                        child: const Text('Select all shown'),
                      ),
                    ],
                  ),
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
                    child: _students.isEmpty
                        ? const Center(
                            child: Text(
                              'No students have joined your school yet. Share '
                              'the school join code from the Overview page.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Ace.inkSoft),
                            ),
                          )
                        : ListView(
                            children: [
                              for (final s in shown)
                                CheckboxListTile(
                                  dense: true,
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  value: _members.contains(s['user_id']),
                                  title: Text(s['name'] as String? ?? ''),
                                  secondary: Avatar(
                                    s['name'] as String? ?? '',
                                    radius: 14,
                                  ),
                                  onChanged: (v) => setState(() {
                                    final id = s['user_id'] as String;
                                    v == true
                                        ? _members.add(id)
                                        : _members.remove(id);
                                  }),
                                ),
                            ],
                          ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Ace.bad),
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _loading || _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save class'),
        ),
      ],
    );
  }
}
