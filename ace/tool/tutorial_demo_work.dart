// Sample data for the ACE tutorial demo: the question bank (topics,
// subtopics and questions shaped like the 2026.12 content load), classes,
// quizzes, assignments and a student's tasks.
//
// The bank is generated from one template per subtopic, so counts, filters
// and searches behave as they do against the real server.
import 'package:ace_app/data/api.dart';

final _now = DateTime.now();
String _at(Duration d) => _now.add(d).toIso8601String();

// --- The bank ----------------------------------------------------------------------

typedef _Sub = (
  String id,
  String title,
  String Function(int n) make,
  int marks,
);

/// AS Mathematics topics (Papers 1, 4 and 5) with their subtopics.
final List<(String id, String ref, String title, String paper, List<_Sub> subs)>
_topics = [
  (
    '9709-1.1',
    '1.1',
    'Quadratics',
    '1',
    [
      (
        'M1.1-S01',
        'Solving factorable quadratics',
        (n) => 'Solve \$x^2-${2 * n + 5}x+${(n + 2) * (n + 3)}=0\$.',
        2,
      ),
      (
        'M1.1-S02',
        'Completing the square and minimum',
        (n) =>
            'Express \$x^2-${2 * n + 4}x+${n * n + 4 * n + 7}\$ in completed-square form and state its minimum and where it occurs.',
        3,
      ),
      (
        'M1.1-S03',
        'Discriminant and number of roots',
        (n) =>
            'Find \$k\$ such that \$x^2-${2 * n + 4}x+k=0\$ has a repeated real root.',
        2,
      ),
    ],
  ),
  (
    '9709-1.2',
    '1.2',
    'Functions',
    '1',
    [
      (
        'M1.2-S01',
        'Inverse functions',
        (n) =>
            'Given \$f(x)=${n + 2}x-3\$, find \$f^{-1}(x)\$ and \$f^{-1}(${n + 2})\$.',
        3,
      ),
      (
        'M1.2-S02',
        'Composite functions and domains',
        (n) =>
            'Given \$f(x)=2x+$n\$ and \$g(x)=x^2\$, find \$fg(x)\$ and \$gf(x)\$.',
        3,
      ),
    ],
  ),
  (
    '9709-1.3',
    '1.3',
    'Coordinate geometry',
    '1',
    [
      (
        'M1.3-S01',
        'Line gradients and perpendiculars',
        (n) =>
            'Find the equation of the line through \$($n, 3)\$ perpendicular to \$y=${n + 1}x-2\$.',
        3,
      ),
      (
        'M1.3-S02',
        'Circle equations and radius',
        (n) =>
            'Find the centre and radius of \$x^2+y^2-${2 * n}x+4y-${n + 4}=0\$.',
        3,
      ),
    ],
  ),
  (
    '9709-1.6',
    '1.6',
    'Series',
    '1',
    [
      (
        'M1.6-S01',
        'Arithmetic series',
        (n) =>
            'An arithmetic series has first term ${n + 3} and common difference 4. Find the sum of the first ${10 + n} terms.',
        2,
      ),
      (
        'M1.6-S02',
        'Geometric series and convergence',
        (n) =>
            'A geometric series has first term ${8 * n} and common ratio \$\\frac{1}{${n + 1}}\$. Find its sum to infinity.',
        2,
      ),
    ],
  ),
  (
    '9709-1.7',
    '1.7',
    'Differentiation',
    '1',
    [
      (
        'M1.7-S01',
        'Stationary points and classification',
        (n) =>
            'For \$y=x^3-${3 * (n + 2) * (n + 2)}x\$, find and classify both stationary points.',
        3,
      ),
      (
        'M1.7-S02',
        'Tangents and normals',
        (n) => 'Find the tangent and normal to \$y=x^2\$ at \$x=${n + 1}\$.',
        3,
      ),
    ],
  ),
  (
    '9709-1.8',
    '1.8',
    'Integration',
    '1',
    [
      (
        'M1.8-S01',
        'Definite integration and area',
        (n) =>
            'Find the area enclosed by \$y=${n + 1}x-x^2\$ and the \$x\$-axis.',
        3,
      ),
      (
        'M1.8-S02',
        'Volumes of revolution',
        (n) =>
            'The region under \$y=\\sqrt{x}\$ from \$x=0\$ to \$x=${n + 1}\$ is rotated through \$2\\pi\$ about the \$x\$-axis. Find the volume.',
        3,
      ),
    ],
  ),
  (
    '9709-4.2',
    '4.2',
    'Straight-line kinematics',
    '4',
    [
      (
        'M4.2-S01',
        'Constant acceleration',
        (n) =>
            'A particle accelerates uniformly from ${n + 1} m s\$^{-1}\$ to ${3 * n + 7} m s\$^{-1}\$ in ${n + 3} s. Find the distance travelled.',
        2,
      ),
    ],
  ),
  (
    '9709-5.3',
    '5.3',
    'Probability',
    '5',
    [
      (
        'M5.3-S01',
        'Conditional probability',
        (n) =>
            'P(A) = 0.${n + 3}, P(B) = 0.5 and P(A ∩ B) = 0.${n + 1}. Find P(A | B).',
        2,
      ),
    ],
  ),
];

/// Already set for Set 1 last week (shows "Already set for …").
const _setBefore = {'ACE26-M1.1-S01-03', 'ACE26-M1.1-S01-04'};

final List<Map<String, dynamic>> _bank = [
  for (final t in _topics)
    for (final s in t.$5)
      for (var n = 2; n <= 8; n++)
        {
          'id': 'ACE26-${s.$1}-0$n',
          'prompt': s.$3(n),
          'kind': 'constructed_response',
          'max_marks': s.$4,
          'difficulty': s.$1 == 'M1.7-S01' ? 'challenge' : 'standard',
          'topic_id': t.$1,
          'topic_ref': t.$2,
          'topic_title': t.$3,
          'subtopic_id': s.$1,
          'subtopic_title': s.$2,
          'paper': t.$4,
          'family_id': s.$1,
          'lesson': s.$2,
          'stage': 'AS',
          'review_status': 'published',
          'is_past_paper': false,
          'school_private': false,
          'has_parts': false,
          'assigned_count': _setBefore.contains('ACE26-${s.$1}-0$n') ? 1 : 0,
          'last_assigned': null,
          'assigned_to_class': _setBefore.contains('ACE26-${s.$1}-0$n'),
        },
];

// --- Students and assignments --------------------------------------------------------

const _class = (
  'k1',
  'AS Maths – Set 1',
  [
    'Amara Okafor',
    'Chidi Nwosu',
    'David Mensah',
    'Ifeoma Obi',
    'Kemi Ade',
    'Musa Ibrahim',
    'Tunde Bello',
    'Zainab Yusuf',
  ],
);

/// An assignment as the staff list and detail return it.
Map<String, dynamic> _assignment(
  String id,
  String title,
  String state, {
  required int submitted,
  required int started,
  int toMark = 0,
  int? average,
  int? limit = 30,
  Duration opens = const Duration(days: -1),
  Duration? due = const Duration(days: 2),
  String release = 'after_submit',
  String channel = 'as-mathematics',
  String subject = 'Mathematics',
  String? klass = 'AS Maths – Set 1',
  int assigned = 8,
}) => {
  'id': id,
  'title': title,
  'channel_id': channel,
  'stage': 'AS',
  'subject': subject,
  'class': klass,
  'opens_at': _at(opens),
  'due_at': due == null ? null : _at(due),
  'time_limit': limit,
  'allow_late': false,
  'results_release': release,
  'released': release == 'after_submit',
  'state': state,
  'author': 'Funmi Adeyemi',
  'is_mine': true,
  'questions': 6,
  'max_marks': 16,
  'assigned': assigned,
  'started': started,
  'submitted': submitted,
  'to_mark': toMark,
  'average': average,
  'created_at': _at(opens),
};

final _detailQuestions = [
  for (final (i, id) in const [
    'ACE26-M1.1-S01-05',
    'ACE26-M1.1-S03-02',
    'ACE26-M1.2-S01-04',
    'ACE26-M1.7-S02-03',
    'ACE26-M1.7-S02-06',
    'ACE26-M1.7-S01-02',
  ].indexed)
    () {
      final q = _bank.firstWhere((b) => b['id'] == id);
      return {
        'id': id,
        'position': i + 1,
        'max_marks': q['max_marks'],
        'prompt': q['prompt'],
        'kind': q['kind'],
        'topic_ref': q['topic_ref'],
        'topic_title': q['subtopic_title'],
        'answered': 6,
        'correct': 0,
        'checked': 0,
        'to_mark': i == 5 ? 2 : 0,
        'average': const [1.8, 1.6, 2.1, 2.3, 1.9, null][i],
      };
    }(),
];

/// Marks per student per question (null = waiting to be marked).
const _grid = {
  'Amara Okafor': [2, 2, 3, 3, 3, 2],
  'Chidi Nwosu': [2, 1, 2, 3, 1, null],
  'David Mensah': [2, 2, 3, 3, 3, 3],
  'Ifeoma Obi': [1, 2, 2, 2, 2, 1],
  'Kemi Ade': [2, 1, 1, 2, 2, null],
  'Musa Ibrahim': [2, 2, 2, 1, 1, 1],
};

Map<String, dynamic> _row(String name) {
  final marks = _grid[name];
  final state = marks != null
      ? 'submitted'
      : name == 'Tunde Bello'
      ? 'in_progress'
      : 'open';
  return {
    'user_id': 'u-$name',
    'name': name,
    'state': state,
    'started_at': state == 'open' ? null : _at(const Duration(hours: -3)),
    'submitted_at': marks != null ? _at(const Duration(hours: -2)) : null,
    'deadline_at': state == 'in_progress'
        ? _at(const Duration(minutes: 14))
        : null,
    'late': false,
    'submit_reason': marks != null ? 'student' : null,
    'score': marks == null
        ? null
        : {
            'awarded': marks.whereType<int>().fold<int>(0, (a, b) => a + b),
            'max': 16,
            'pending': marks.where((m) => m == null).length,
          },
    'cells': marks == null
        ? {}
        : {
            for (final (i, q) in _detailQuestions.indexed)
              q['id']: {
                'attempt_id': 'a-$name-$i',
                'status': 'not_auto_checked',
                'state': marks[i] == null ? 'needs_review' : 'teacher_marked',
                'awarded': marks[i],
                'blank': false,
              },
          },
  };
}

// --- The student's task: AS Physics, timed, with a calculator ------------------------

final _taskQuestions = [
  {
    'id': 'ACE26-P01-S01-03-MC',
    'kind': 'multiple_choice',
    'prompt_markdown':
        'A length is measured as (25 ± 1) mm. What is the percentage uncertainty?',
    'parts': [],
    'options': [
      {'label': 'A', 'text': '2 %'},
      {'label': 'B', 'text': '4 %'},
      {'label': 'C', 'text': '8 %'},
      {'label': 'D', 'text': '25 %'},
    ],
    'max_marks': 1,
    'answer_unit': null,
  },
  {
    'id': 'ACE26-P02-S01-04',
    'kind': 'constructed_response',
    'prompt_markdown':
        'A car accelerates uniformly from 4.0 m s\$^{-1}\$ to 19.0 m s\$^{-1}\$ in 6.0 s. Calculate its acceleration and the distance it travels.',
    'parts': [],
    'options': null,
    'max_marks': 3,
    'answer_unit': null,
  },
  {
    'id': 'ACE26-P02-S02-03-MC',
    'kind': 'multiple_choice',
    'prompt_markdown':
        'A ball is dropped from rest. Ignoring air resistance, how far does it fall in 3.0 s? (g = 9.81 m s\$^{-2}\$)',
    'parts': [],
    'options': [
      {'label': 'A', 'text': '14.7 m'},
      {'label': 'B', 'text': '29.4 m'},
      {'label': 'C', 'text': '44.1 m'},
      {'label': 'D', 'text': '88.3 m'},
    ],
    'max_marks': 1,
    'answer_unit': null,
  },
];

Map<String, dynamic> _task(
  String id,
  String title,
  String state, {
  String subject = 'Physics',
  int? limit = 20,
  Duration due = const Duration(days: 1, hours: 3),
  int questions = 3,
  int marks = 5,
}) => {
  'id': id,
  'title': title,
  'subject': subject,
  'stage': 'AS',
  'teacher': 'Mr Okoro',
  'opens_at': _at(const Duration(hours: -20)),
  'due_at': _at(due),
  'time_limit': limit,
  'allow_late': false,
  'allow_calculator': true,
  'instructions': 'Show your working for calculations. Give answers to 3 s.f.',
  'questions': questions,
  'max_marks': marks,
  'state': state,
  'started_at': null,
  'deadline_at': null,
  'submitted_at': state == 'submitted' ? _at(const Duration(days: -2)) : null,
  'late': false,
  'released': state == 'submitted',
  'results_release': 'after_submit',
  'score': state == 'submitted'
      ? {'awarded': 11, 'max': 14, 'pending': 0}
      : null,
};

mixin DemoWork on AceApi {
  bool _released = false;

  /// The student hands the physics task in during the video.
  static bool handedIn = false;

  // Bank ---------------------------------------------------------------------

  @override
  Future<List<Map<String, dynamic>>> bankTopics(String channelId) async => [
    for (final t in _topics)
      {
        'id': t.$1,
        'ref': t.$2,
        'title': t.$3,
        'papers': [t.$4],
        'stages': t.$4 == '4' || t.$4 == '5' ? ['AS', 'A2'] : ['AS'],
        'prerequisite': false,
        'questions': _bank.where((q) => q['topic_id'] == t.$1).length,
        'subtopics': [
          for (final s in t.$5)
            {
              'id': s.$1,
              'title': s.$2,
              'questions': _bank.where((q) => q['subtopic_id'] == s.$1).length,
            },
        ],
      },
  ];

  @override
  Future<Map<String, dynamic>> questionBank({
    required String channelId,
    List<String>? topics,
    List<String>? kinds,
    List<String>? difficulty,
    String source = 'all',
    String? search,
    String? classId,
    bool hideAssigned = false,
    int limit = 50,
    int offset = 0,
    List<String>? subtopics,
  }) async {
    final scoped = topics != null || subtopics != null;
    final s = search?.toLowerCase();
    final hits = [
      for (final q in _bank)
        if ((!scoped ||
                (topics ?? const []).contains(q['topic_id']) ||
                (subtopics ?? const []).contains(q['subtopic_id'])) &&
            (kinds == null || kinds.contains(q['kind'])) &&
            (s == null ||
                '${q['prompt']} ${q['subtopic_title']} ${q['topic_title']}'
                    .toLowerCase()
                    .contains(s)) &&
            !(hideAssigned && q['assigned_to_class'] == true))
          {
            ...q,
            'assigned_to_class':
                classId != null && q['assigned_to_class'] == true,
          },
    ];
    return {
      'total': hits.length,
      'items': hits.skip(offset).take(limit).toList(),
    };
  }

  @override
  Future<Map<String, dynamic>> bankQuestion(String id) async {
    final q = _bank.firstWhere((b) => b['id'] == id);
    return {
      ...q,
      'prompt_markdown': q['prompt'],
      'parts': [],
      'options': null,
      'answer_unit': null,
      'provenance': 'ACE original',
      'topic': {'ref': q['topic_ref'], 'title': q['topic_title']},
      'key': {
        'answer': 'See the worked solution.',
        'worked_solution': ['Factorise.', 'Set each factor to zero.'],
        'rubric': [
          {'criterion': 'Correct factorisation.', 'marks': 1},
          {'criterion': 'Both roots.', 'marks': 1},
        ],
      },
    };
  }

  @override
  Future<String> saveQuiz({
    String? id,
    required String channelId,
    required String title,
    String? instructions,
    required List<String> questionIds,
  }) async => id ?? 'z-new';

  @override
  Future<List<Map<String, dynamic>>> quizzes() async => [
    for (final (i, t) in const [
      ('Quadratics and tangents check', 6, 16, 1),
      ('Functions: inverses and composites', 8, 22, 2),
      ('Series warm-up', 5, 10, 0),
    ].indexed)
      {
        'id': 'z$i',
        'title': t.$1,
        'channel_id': 'as-mathematics',
        'stage': 'AS',
        'subject': 'Mathematics',
        'questions': t.$2,
        'max_marks': t.$3,
        'assigned': t.$4,
        'author': i == 1 ? 'Kola Martins' : 'Funmi Adeyemi',
        'is_mine': i != 1,
        'updated_at': _at(Duration(hours: -5 - 30 * i)),
      },
  ];

  // Classes ----------------------------------------------------------------------

  @override
  Future<List<Map<String, dynamic>>> classes() async => [
    {
      'id': _class.$1,
      'name': _class.$2,
      'channel_id': 'as-mathematics',
      'stage': 'AS',
      'subject': 'Mathematics',
      'teacher': 'Funmi Adeyemi',
      'is_mine': true,
      'students': 24,
      'covered': 3,
    },
    {
      'id': 'k2',
      'name': 'AS Maths – Set 2',
      'channel_id': 'as-mathematics',
      'stage': 'AS',
      'subject': 'Mathematics',
      'teacher': 'Kola Martins',
      'is_mine': false,
      'students': 21,
      'covered': 5,
    },
    {
      'id': 'k3',
      'name': 'AS Physics – Lower Sixth',
      'channel_id': 'as-physics',
      'stage': 'AS',
      'subject': 'Physics',
      'teacher': 'Emeka Okoro',
      'is_mine': false,
      'students': 18,
      'covered': 4,
    },
  ];

  @override
  Future<Map<String, dynamic>> classDetail(String id) async => {
    'id': id,
    'name': _class.$2,
    'channel_id': 'as-mathematics',
    'members': [
      for (final n in _class.$3) {'user_id': 'u-$n', 'name': n},
    ],
    'covered': ['9709-1.1', '9709-1.2', '9709-1.7'],
  };

  @override
  Future<int> setClassTopics(String classId, List<String> topics) async =>
      topics.length;

  // Assignments (staff) ------------------------------------------------------------

  @override
  Future<String> assignQuiz({
    required String quizId,
    String? classId,
    List<String> students = const [],
    DateTime? opensAt,
    DateTime? dueAt,
    int? timeLimitMinutes,
    bool allowLate = false,
    bool allowCalculator = true,
    bool shuffle = false,
    String resultsRelease = 'after_submit',
    String? title,
  }) async => 'a1';

  @override
  Future<List<Map<String, dynamic>>> assignments() async => [
    _assignment(
      'a1',
      'Quadratics and tangents check',
      'open',
      submitted: 6,
      started: 7,
      toMark: 2,
      average: 76,
    ),
    _assignment(
      'a4',
      'Kinematics: suvat practice',
      'open',
      submitted: 11,
      started: 14,
      average: 68,
      channel: 'as-physics',
      subject: 'Physics',
      klass: 'AS Physics – Lower Sixth',
      limit: 20,
      assigned: 18,
    ),
    _assignment(
      'a2',
      'Functions: inverses and composites',
      'scheduled',
      submitted: 0,
      started: 0,
      opens: const Duration(days: 3),
      due: const Duration(days: 6),
      release: 'after_due',
    ),
    _assignment(
      'a3',
      'Series warm-up',
      'closed',
      submitted: 22,
      started: 23,
      average: 81,
      assigned: 24,
      opens: const Duration(days: -9),
      due: const Duration(days: -4),
      limit: null,
    ),
  ];

  @override
  Future<Map<String, dynamic>> assignmentDetail(String id) async => {
    ..._assignment(
      id,
      'Quadratics and tangents check',
      'open',
      submitted: 6,
      started: 7,
      toMark: 2,
      average: 76,
      release: 'manual',
    ),
    'released': _released,
    'instructions': 'Show all working. Calculators allowed.',
    'quiz_id': 'z0',
    'class': {'id': _class.$1, 'name': _class.$2},
    'allow_calculator': true,
    'shuffle': false,
    'released_at': null,
    'closed_at': null,
    'server_now': _now.toIso8601String(),
    'questions': _detailQuestions,
    'students': [for (final n in _class.$3) _row(n)],
  };

  @override
  Future<void> updateAssignment(
    String id, {
    DateTime? dueAt,
    bool clearDue = false,
    bool? allowLate,
    String? resultsRelease,
    bool releaseNow = false,
    bool closeNow = false,
    bool reopen = false,
    List<String>? addStudents,
  }) async {
    if (releaseNow) _released = true;
  }

  // The student's side ----------------------------------------------------------------

  @override
  Future<List<Map<String, dynamic>>> myTasks() async => [
    _task('t1', 'Kinematics: suvat practice', handedIn ? 'submitted' : 'open'),
    _task(
      't2',
      'Quadratics and tangents check',
      'open',
      subject: 'Mathematics',
      limit: 30,
      due: const Duration(days: 2, hours: 5),
      questions: 6,
      marks: 16,
    ),
    {
      ..._task(
        't3',
        'Functions: inverses and composites',
        'upcoming',
        subject: 'Mathematics',
        questions: 8,
        marks: 22,
        due: const Duration(days: 6),
      ),
      'opens_at': _at(const Duration(days: 3)),
    },
    _task(
      't4',
      'Series warm-up',
      'submitted',
      subject: 'Mathematics',
      limit: null,
      questions: 5,
      marks: 14,
    ),
  ];

  @override
  Future<Map<String, dynamic>> openAssignment(String id) async => {
    'id': id,
    'title': 'Kinematics: suvat practice',
    'instructions':
        'Show your working for calculations. Give answers to 3 s.f.',
    'started_at': _now.toIso8601String(),
    'deadline_at': _at(const Duration(minutes: 20)),
    'server_now': _now.toIso8601String(),
    'allow_calculator': true,
    'answers': {},
    'saved_at': null,
    'questions': _taskQuestions,
  };

  @override
  Future<Map<String, dynamic>> saveAnswers(
    String id,
    Map<String, dynamic> answers,
  ) async => {'status': 'saved', 'saved_at': DateTime.now().toIso8601String()};

  @override
  Future<Map<String, dynamic>> submitAssignment(
    String id,
    Map<String, dynamic> answers,
  ) async {
    handedIn = true;
    return assignmentResult(id);
  }

  @override
  Future<Map<String, dynamic>> assignmentResult(String id) async => {
    'id': id,
    'title': 'Kinematics: suvat practice',
    'subject': 'Physics',
    'stage': 'AS',
    'state': 'submitted',
    'submitted_at': DateTime.now().toIso8601String(),
    'submit_reason': 'student',
    'late': false,
    'due_at': _at(const Duration(days: 1, hours: 3)),
    'results_release': 'after_submit',
    'released': true,
    'score': {'awarded': 2, 'max': 5, 'pending': 1},
    'questions': [
      {
        ..._taskQuestions[0],
        'response': {'option': 'B'},
        'status': 'option_match',
        'state': 'final_answer_checked',
        'awarded': 1,
        'key': {
          'correct_option': 'B',
          'answer': 'B. 4 %',
          'worked_solution': ['1 ÷ 25 = 0.04.', '0.04 × 100 = 4 %.'],
        },
      },
      {
        ..._taskQuestions[1],
        'response': {
          'working_text':
              'a = (19 - 4) / 6 = 2.5 m s^-2\ns = (4 + 19)/2 × 6\ns = 69 m',
          'final_answer': null,
        },
        'status': 'not_auto_checked',
        'state': 'needs_review',
        'awarded': null,
        'key': null,
      },
      {
        ..._taskQuestions[2],
        'response': {'option': 'C'},
        'status': 'option_match',
        'state': 'final_answer_checked',
        'awarded': 1,
        'key': {
          'correct_option': 'C',
          'answer': 'C. 44.1 m',
          'worked_solution': ['s = ½gt².', 's = 0.5 × 9.81 × 3.0² = 44.1 m.'],
        },
      },
    ],
  };
}
