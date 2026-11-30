// Tutorial demo build: the real Kidversity app (real router, menus and
// screens) with sample data, so the tutorial videos can film every role
// without real accounts.
//
//   flutter build web --release -t tool/tutorial_demo.dart -o build/tutorial_demo
//
// Open /?view=<path>, e.g. /?view=/teacher/results. The role is taken from
// the path (student, teacher, parent, school). /, /auth and /onboarding are
// signed out.
//
// Nothing here talks to Supabase: Supabase is never initialised, every
// provider a filmed page reads is overridden with the sample data below, and
// the Mandarin course comes from the approved pack bundled with the app.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kidversity/data/app_state.dart';
import 'package:kidversity/data/auth_state.dart';
import 'package:kidversity/data/mandarin_foundation_data.dart';
import 'package:kidversity/data/products.dart';
import 'package:kidversity/data/records_providers.dart';
import 'package:kidversity/data/supabase_auth.dart';
import 'package:kidversity/features/student/past_questions_hub_screen.dart';
import 'package:kidversity/features/student/rope_pull_screen.dart';
import 'package:kidversity/models/class_board_models.dart';
import 'package:kidversity/models/family_models.dart';
import 'package:kidversity/models/learning_records_models.dart';
import 'package:kidversity/models/models.dart';
import 'package:kidversity/models/results_models.dart';
import 'package:kidversity/models/rope_pull_models.dart';
import 'package:kidversity/models/school_models.dart';
import 'package:kidversity/models/user_preferences.dart';
import 'package:kidversity/router/app_router.dart';
import 'package:kidversity/services/comm_service.dart';
import 'package:kidversity/services/family_service.dart';
import 'package:kidversity/services/foundation_progress_service.dart';
import 'package:kidversity/services/results_service.dart';
import 'package:kidversity/services/supabase_service.dart';
import 'package:kidversity/theme/app_theme.dart';
import 'package:kidversity/widgets/rope_arena.dart';

final _now = DateTime.now();
DateTime _ago({int days = 0, int hours = 0, int minutes = 0}) =>
    _now.subtract(Duration(days: days, hours: hours, minutes: minutes));

// --- The class: JSS 2A at Pearls Garden School, taught by Mrs Adeyemi --------

const _classId = 'c1';
const _pupils = [
  ('tomi', 'Tomi Okafor', '🦊'),
  ('ada', 'Ada Eze', '🐼'),
  ('caleb', 'Caleb Lawal', '🦁'),
  ('bella', 'Bella Tijani', '🐨'),
  ('aisha', 'Aisha Bello', '🐯'),
  ('dami', 'Dami Musa', '🐸'),
];

FoundationStudentProgress _learner(
  String id,
  int done,
  double avg,
  int daysAgo,
  int thisWeek,
  LearningMovement movement, [
  List<String> reasons = const [],
]) {
  final p = _pupils.firstWhere((p) => p.$1 == id);
  return FoundationStudentProgress(
    userId: id,
    name: p.$2,
    avatarEmoji: p.$3,
    completedLessonIds: {for (var i = 1; i <= done; i++) 'l$i'},
    averageScore: avg,
    scoresByLesson: const {},
    weakItemIds: const [],
    lastCompletedAt: _ago(days: daysAgo),
    lessonsThisWeek: thisWeek,
    movement: movement,
    attentionReasons: reasons,
  );
}

final _dashboard = FoundationClassDashboard(
  generatedAt: _now,
  students: [
    _learner('caleb', 3, 52, 6, 0, LearningMovement.struggling, [
      'No lesson for 6 days',
    ]),
    _learner('bella', 5, 61, 0, 1, LearningMovement.quiet, [
      'Missed tones 4 times in lesson 5',
    ]),
    _learner('tomi', 2, 78, 0, 3, LearningMovement.rising),
    _learner('aisha', 11, 91, 1, 2, LearningMovement.steady),
    _learner('ada', 8, 84, 0, 2, LearningMovement.rising),
    _learner('dami', 4, 64, 2, 1, LearningMovement.steady),
  ],
  classHotspots: const [
    StruggleItem(key: 'a', label: '谢谢 xièxie', detail: 'Tones', missCount: 15),
    StruggleItem(
      key: 'b',
      label: '多少 duōshao',
      detail: 'Meaning',
      missCount: 9,
    ),
  ],
);

final _classStudents = [
  for (final p in _pupils)
    ClassStudent(userId: p.$1, name: p.$2.split(' ').first, avatar: p.$3),
];

ClassAssignment _assignment(
  String id,
  AssignmentKind kind,
  String title,
  int dueIn,
  Map<String, dynamic> config,
) => ClassAssignment(
  id: id,
  classId: _classId,
  kind: kind,
  title: title,
  config: config,
  dueAt: _now.add(Duration(days: dueIn)),
  createdAt: _ago(days: 2),
);

AssignmentSubmission _sub(String a, String u, int c) => AssignmentSubmission(
  assignmentId: a,
  userId: u,
  correct: c,
  total: 10,
  completedAt: _ago(hours: 5),
);

final _assignments = [
  AssignmentProgress(
    assignment: _assignment(
      'a1',
      AssignmentKind.maths,
      'Maths level 4: fractions',
      1,
      const {'level': 4},
    ),
    students: _classStudents,
    submissions: {
      'tomi': _sub('a1', 'tomi', 8),
      'ada': _sub('a1', 'ada', 9),
      'aisha': _sub('a1', 'aisha', 10),
    },
    lessonScores: const {},
  ),
  AssignmentProgress(
    assignment: _assignment(
      'a2',
      AssignmentKind.lesson,
      'Mandarin lessons 6 and 7',
      3,
      const {},
    ),
    students: _classStudents,
    submissions: const {},
    lessonScores: const {'tomi': 80, 'aisha': 92},
  ),
];

SchoolOverview _school(String viewerRole) => SchoolOverview.fromJson({
  'school_id': 's1',
  'school_name': 'Pearls Garden School',
  'viewer_role': viewerRole,
  'student_count': 6,
  'classes': [
    {
      'id': _classId,
      'name': 'JSS 2A',
      'teacher_id': 't1',
      'teacher_name': 'Mrs. Adeyemi',
      'member_count': 6,
      'join_code': 'K7Q42M',
    },
    {
      'id': 'c2',
      'name': 'JSS 3B',
      'teacher_id': '',
      'member_count': 0,
      'join_code': 'P3R7TA',
    },
  ],
  'entries': [],
});

final _directory = SchoolDirectory.fromJson({
  'teachers': [
    {
      'user_id': 't1',
      'display_name': 'Funmi Adeyemi',
      'email': 'funmi@example.com',
      'role': 'teacher',
      'class_ids': [_classId],
    },
  ],
  'students': [
    for (final p in _pupils)
      {
        'user_id': p.$1,
        'display_name': p.$2,
        'email': '${p.$1}@example.com',
        'role': 'student',
        'class_ids': [_classId],
      },
  ],
  'people': [],
});

final _schoolAdmin = SchoolAdminInfo.fromJson({
  'school_id': 's1',
  'school_name': 'Pearls Garden School',
  'staff_code': 'KQ7M-4TZP',
  'invites': [
    {'id': 'i1', 'email': 'mr.eze@example.com', 'role': 'teacher'},
  ],
  'staff': [
    {
      'user_id': 'me',
      'display_name': 'Chidi Okoro',
      'email': 'chidi@example.com',
      'role': 'admin',
      'classes': [],
    },
    {
      'user_id': 't1',
      'display_name': 'Funmi Adeyemi',
      'email': 'funmi@example.com',
      'role': 'teacher',
      'classes': [
        {'id': _classId, 'name': 'JSS 2A'},
      ],
    },
  ],
});

final _roster = [
  for (final (i, p) in _pupils.indexed)
    StudentPerformance(
      userId: p.$1,
      name: p.$2,
      avatarEmoji: p.$3,
      overallMastery: [0.78, 0.84, 0.52, 0.61, 0.91, 0.64][i],
      lessonsDone: [7, 8, 3, 5, 11, 4][i],
      strength: [
        'Tones',
        'Vocabulary',
        'Listening',
        'Greetings',
        'Reading',
        'Numbers',
      ][i],
      growthArea: [
        'Measure words',
        'Tones',
        'Tones',
        'Tones',
        'Dialogue',
        'Questions',
      ][i],
      weeklyActivity: const [0.4, 0.7, 0.2, 0.9, 0.6, 0.3, 0.5],
    ),
];

ClassBoardSnapshot _board({required bool teacher}) =>
    ClassBoardSnapshot.fromJson({
      'class_id': _classId,
      'class_name': 'JSS 2A',
      'week_start': _ago(days: _now.weekday - 1).toIso8601String(),
      'viewer_opted_in': true,
      'viewer_is_teacher': teacher,
      'member_count': 6,
      'hidden_count': 1,
      'entries': [
        for (final (i, e) in [
          ('aisha', 420, 4),
          ('tomi', 360, 3),
          ('ada', 310, 3),
          ('dami', 150, 1),
          ('bella', 90, 1),
        ].indexed)
          {
            'user_id': e.$1,
            'display_name': _pupils
                .firstWhere((p) => p.$1 == e.$1)
                .$2
                .split(' ')
                .first,
            'avatar': _pupils.firstWhere((p) => p.$1 == e.$1).$3,
            'weekly_xp': e.$2,
            'weekly_lessons': e.$3,
            'total_xp': e.$2 * 4,
            'total_lessons': e.$3 * 3,
            'opted_in': true,
            'is_you': !teacher && e.$1 == 'tomi',
            'rank': i + 1,
          },
      ],
    });

// --- The family: Ngozi Okafor with Tomi and Kemi -----------------------------

final _family = FamilyOverview.fromJson({
  'family_id': 'f',
  'link_code': 'FAM-8K2QD',
  'stats': {},
  'learners': [
    {
      'user_id': 'tomi',
      'display_name': 'Tomi Okafor',
      'avatar_emoji': '🦊',
      'xp': 1240,
      'streak_days': 12,
      'minutes_learned': 340,
      'last_activity_date': _now.toIso8601String(),
      'subjects': [
        {
          'subject_id': 'mandarin',
          'lessons_total': 30,
          'lessons_completed': 2,
          'next_sequence': 3,
        },
        {
          'subject_id': 'maths',
          'lessons_total': 20,
          'lessons_completed': 4,
          'next_sequence': 5,
        },
      ],
    },
    {
      'user_id': 'kemi',
      'display_name': 'Kemi Okafor',
      'avatar_emoji': '🐰',
      'xp': 300,
      'streak_days': 3,
      'minutes_learned': 45,
      'subjects': [
        {
          'subject_id': 'mandarin',
          'lessons_total': 30,
          'lessons_completed': 1,
          'next_sequence': 3,
        },
      ],
    },
  ],
});

// --- Results: targets and official scores ---------------------------------------

const _english = 'subj-english';
const _maths = 'subj-maths';
const _science = 'subj-science';

const _subjects = [
  SchoolSubject(_english, 'English'),
  SchoolSubject(_maths, 'Mathematics'),
  SchoolSubject(_science, 'Basic Science'),
];

// pupil -> subject -> (target, baseline, latest)
const _scores = <String, Map<String, (double, double, double?)>>{
  'tomi': {
    _english: (70, 61, 72),
    _maths: (65, 45, 58),
    _science: (65, 52, 66),
  },
  'ada': {_english: (75, 70, 81), _maths: (70, 64, 72), _science: (70, 66, 74)},
  'caleb': {
    _english: (60, 48, 55),
    _maths: (60, 40, 47),
    _science: (60, 50, 58),
  },
  'bella': {
    _english: (65, 58, 67),
    _maths: (60, 55, 62),
    _science: (65, 60, null),
  },
  'aisha': {
    _english: (85, 80, 88),
    _maths: (85, 82, 90),
    _science: (80, 78, 84),
  },
  'dami': {
    _english: (65, 59, 63),
    _maths: (65, 60, 68),
    _science: (60, 55, 61),
  },
};

final _classResults = ClassResults(
  termLabel: 'First term 2026/2027',
  subjects: _subjects,
  pupils: [
    for (final p in _pupils)
      ClassPupilResults(
        studentId: p.$1,
        displayName: p.$2,
        avatarEmoji: p.$3,
        openSupport: switch (p.$1) {
          'tomi' => 1,
          'caleb' => 2,
          _ => 0,
        },
        scores: {
          for (final s in _subjects)
            s.id: ScoreCell(
              target: _scores[p.$1]![s.id]!.$1,
              latest: _scores[p.$1]![s.id]!.$3,
            ),
        },
      ),
  ],
);

PupilProfile _pupilProfile(String id, {required bool canEdit}) {
  final p = _pupils.firstWhere((p) => p.$1 == id);
  return PupilProfile(
    studentId: id,
    displayName: p.$2,
    avatarEmoji: p.$3,
    schoolName: 'Pearls Garden School',
    className: 'JSS 2A',
    termLabel: 'First term 2026/2027',
    canEdit: canEdit,
    xp: 1240,
    level: 3,
    streakDays: 12,
    lessonsCompleted: 23,
    subjects: [
      for (final s in _subjects)
        () {
          final (target, baseline, latest) = _scores[id]![s.id]!;
          return SubjectProgress(
            subjectId: s.id,
            name: s.name,
            target: target,
            baseline: baseline,
            latest: latest,
            results: [
              ResultEntry(
                id: '${s.id}-b',
                kind: ResultKind.baseline,
                title: 'Start of term',
                score: baseline,
                assessedOn: DateTime(2026, 9, 15),
              ),
              if (latest != null)
                ResultEntry(
                  id: '${s.id}-t',
                  kind: ResultKind.test,
                  title: switch (s.id) {
                    _english => 'Reading comprehension',
                    _maths => 'Fractions test',
                    _ => 'Living things',
                  },
                  score: latest,
                  assessedOn: DateTime(2026, 11, 6),
                ),
            ],
          );
        }(),
    ],
  );
}

final _support = <String, List<SupportAction>>{
  'tomi': [
    SupportAction(
      id: 'sa1',
      action:
          'Ten minutes of fraction practice after break, three times a week',
      status: 'open',
      subjectId: _maths,
      subject: 'Mathematics',
      owner: 'Mrs Adeyemi',
      dueOn: _now.add(const Duration(days: 12)),
      shared: true,
      by: 'Funmi Adeyemi',
      createdAt: _ago(days: 3),
    ),
    SupportAction(
      id: 'sa0',
      action: 'Read one short story aloud each evening',
      status: 'done',
      subjectId: _english,
      subject: 'English',
      owner: 'Parent at home',
      dueOn: _ago(days: 10),
      outcome: 'Reading test went from 61% to 72%.',
      shared: true,
      by: 'Funmi Adeyemi',
      createdAt: _ago(days: 40),
    ),
  ],
};

// --- Communication Book -------------------------------------------------------

final _classMessages = ClassMessages.fromJson({
  'guardians_linked': 9,
  'pupils': 6,
  'messages': [
    {
      'id': 'm1',
      'kind': 'announcement',
      'subject': 'Science trip on Friday',
      'body':
          'We visit the botanical garden on Friday. Please send a packed lunch and a water bottle, and sign the consent slip in your child\'s bag.',
      'needs_ack': true,
      'created_at': _ago(hours: 20).toIso8601String(),
      'author': 'Funmi Adeyemi',
      'class_name': 'JSS 2A',
      'recipients': 9,
      'viewed': 7,
      'acknowledged': 5,
      'replies': 2,
    },
    {
      'id': 'm2',
      'kind': 'private',
      'subject': 'Tomi\'s fractions plan',
      'body':
          'Tomi is close to his maths target. We are adding ten minutes of fraction practice after break. A little practice at home would help too.',
      'needs_ack': false,
      'created_at': _ago(days: 3).toIso8601String(),
      'author': 'Funmi Adeyemi',
      'class_name': 'JSS 2A',
      'student': 'Tomi Okafor',
      'recipients': 1,
      'viewed': 1,
      'acknowledged': 0,
      'replies': 1,
    },
    {
      'id': 'm3',
      'kind': 'announcement',
      'subject': 'Mid-term test timetable',
      'body':
          'Mid-term tests start on Monday 8 December. The full timetable is below.',
      'needs_ack': false,
      'created_at': _ago(days: 6).toIso8601String(),
      'author': 'Funmi Adeyemi',
      'class_name': 'JSS 2A',
      'recipients': 9,
      'viewed': 9,
      'acknowledged': 0,
      'replies': 0,
    },
  ],
});

final _messageTeacher = CommMessage.fromJson({
  'id': 'm1',
  'kind': 'announcement',
  'subject': 'Science trip on Friday',
  'body':
      'Dear parents,\n\nOn Friday we visit the botanical garden as part of our "Living things" topic. Please send a packed lunch and a water bottle, and sign the consent slip in your child\'s bag.\n\nWe leave at 9:00 and return by 1:30.\n\nThank you,\nMrs Adeyemi',
  'needs_ack': true,
  'created_at': _ago(hours: 20).toIso8601String(),
  'can_manage': true,
  'author': 'Funmi Adeyemi',
  'class_name': 'JSS 2A',
  'recipients': [
    for (final (i, r) in [
      ('Ngozi Okafor', 'Tomi Okafor', true, true),
      ('Chinedu Eze', 'Ada Eze', true, true),
      ('Amaka Eze', 'Ada Eze', true, false),
      ('Bola Lawal', 'Caleb Lawal', false, false),
      ('Yemi Tijani', 'Bella Tijani', true, true),
      ('Hauwa Bello', 'Aisha Bello', true, true),
      ('Musa Bello', 'Aisha Bello', true, false),
      ('Sade Musa', 'Dami Musa', true, true),
      ('Ibrahim Musa', 'Dami Musa', false, false),
    ].indexed)
      {
        'guardian': r.$1,
        'student': r.$2,
        'viewed_at': r.$3 ? _ago(hours: 18 - i).toIso8601String() : null,
        'acknowledged_at': r.$4 ? _ago(hours: 17 - i).toIso8601String() : null,
      },
  ],
  'replies': [
    {
      'body': 'Tomi has a nut allergy. I\'ll pack his own lunch. Thank you!',
      'author': 'Ngozi Okafor',
      'mine': false,
      'from_staff': false,
      'created_at': _ago(hours: 16).toIso8601String(),
    },
    {
      'body': 'Thank you for letting me know. I\'ve noted it on the trip list.',
      'author': 'Funmi Adeyemi',
      'mine': true,
      'from_staff': true,
      'created_at': _ago(hours: 15).toIso8601String(),
    },
  ],
});

CommMessage _messageParent({
  required bool acknowledged,
}) => CommMessage.fromJson({
  'id': 'm1',
  'kind': 'announcement',
  'subject': 'Science trip on Friday',
  'body':
      'Dear parents,\n\nOn Friday we visit the botanical garden as part of our "Living things" topic. Please send a packed lunch and a water bottle, and sign the consent slip in your child\'s bag.\n\nWe leave at 9:00 and return by 1:30.\n\nThank you,\nMrs Adeyemi',
  'needs_ack': true,
  'created_at': _ago(hours: 20).toIso8601String(),
  'can_manage': false,
  'author': 'Funmi Adeyemi',
  'class_name': 'JSS 2A',
  'mine': {
    'viewed_at': _ago(minutes: 1).toIso8601String(),
    'acknowledged_at': acknowledged ? _now.toIso8601String() : null,
  },
  'recipients': [],
  'replies': [],
});

List<CommSummary> _inbox() => [
  CommSummary.fromJson({
    'id': 'm1',
    'kind': 'announcement',
    'subject': 'Science trip on Friday',
    'body':
        'We visit the botanical garden on Friday. Please send a packed lunch and a water bottle.',
    'needs_ack': true,
    'created_at': _ago(hours: 20).toIso8601String(),
    'author': 'Funmi Adeyemi',
    'class_name': 'JSS 2A',
  }),
  CommSummary.fromJson({
    'id': 'm2',
    'kind': 'private',
    'subject': 'Tomi\'s fractions plan',
    'body':
        'Tomi is close to his maths target. We are adding ten minutes of fraction practice after break.',
    'needs_ack': false,
    'created_at': _ago(days: 3).toIso8601String(),
    'author': 'Funmi Adeyemi',
    'class_name': 'JSS 2A',
    'student': 'Tomi Okafor',
    'viewed_at': _ago(days: 2).toIso8601String(),
  }),
  CommSummary.fromJson({
    'id': 'm3',
    'kind': 'announcement',
    'subject': 'Mid-term test timetable',
    'body': 'Mid-term tests start on Monday 8 December.',
    'needs_ack': false,
    'created_at': _ago(days: 6).toIso8601String(),
    'author': 'Funmi Adeyemi',
    'class_name': 'JSS 2A',
    'viewed_at': _ago(days: 5).toIso8601String(),
  }),
];

final _batches = [
  ScoreBatch.fromJson({
    'id': 'b1',
    'kind': 'test',
    'title': 'Fractions test',
    'rows': 18,
    'assessed_on': '2026-11-06',
    'file_name': 'jss2a-fractions.xlsx',
    'by': 'Funmi Adeyemi',
    'created_at': _ago(days: 3).toIso8601String(),
  }),
  ScoreBatch.fromJson({
    'id': 'b0',
    'kind': 'baseline',
    'title': 'Start of term',
    'rows': 18,
    'assessed_on': '2026-09-15',
    'file_name': 'baseline.csv',
    'by': 'Funmi Adeyemi',
    'created_at': _ago(days: 70).toIso8601String(),
  }),
];

// --- What the recorder types, so the screens can show the result ------------

/// The announcement the teacher writes on film.
const demoAnnouncementSubject = 'Sports day on 12 December';
const demoAnnouncementBody =
    'Sports day is on Friday 12 December. Pupils should wear their house T-shirt and bring a water bottle.';

/// The support action the teacher adds for Tomi on film.
const demoSupportAction = 'Times-tables practice for ten minutes each evening';

/// The parent's reply on film.
const demoParentReply =
    'Thank you. Tomi will bring his lunch and the signed slip.';

/// Each provider below answers the first read with the starting data and
/// later reads (after the screen saves something) with the result.
final _reads = <String, int>{};
int _read(String key) => _reads[key] = (_reads[key] ?? 0) + 1;

ClassMessages _classMessagesNow() {
  if (_read('classMessages') == 1) return _classMessages;
  return ClassMessages(
    guardiansLinked: _classMessages.guardiansLinked,
    pupils: _classMessages.pupils,
    messages: [
      CommSummary(
        id: 'm9',
        private: false,
        subject: demoAnnouncementSubject,
        preview: demoAnnouncementBody,
        needsAck: true,
        createdAt: DateTime.now(),
        author: 'Funmi Adeyemi',
        className: 'JSS 2A',
        recipients: 9,
      ),
      ..._classMessages.messages,
    ],
  );
}

List<SupportAction> _supportNow(String id, UserRole? role) {
  final base = [
    for (final a in _support[id] ?? const <SupportAction>[])
      if (role == UserRole.teacher || a.shared) a,
  ];
  if (id != 'tomi' || _read('support-$id') == 1) return base;
  return [
    SupportAction(
      id: 'sa9',
      action: demoSupportAction,
      status: 'open',
      subjectId: _maths,
      subject: 'Mathematics',
      owner: 'Parent at home',
      dueOn: _now.add(const Duration(days: 14)),
      shared: true,
      by: 'Funmi Adeyemi',
      createdAt: DateTime.now(),
    ),
    ...base,
  ];
}

List<ScoreBatch> _batchesNow() {
  if (_read('batches') == 1) return _batches;
  return [
    ScoreBatch(
      id: 'b2',
      kind: ResultKind.test,
      title: 'Mid-term test',
      rows: 17,
      assessedOn: DateTime.now(),
      fileName: 'JSS2A mid-term.csv',
      by: 'Funmi Adeyemi',
      createdAt: DateTime.now(),
    ),
    ..._batches,
  ];
}

CommMessage _parentMessageNow() {
  final n = _read('parentMessage');
  final m = _messageParent(acknowledged: n >= 2);
  if (n < 3) return m;
  return CommMessage(
    id: m.id,
    private: m.private,
    subject: m.subject,
    body: m.body,
    needsAck: m.needsAck,
    canManage: false,
    createdAt: m.createdAt,
    author: m.author,
    className: m.className,
    myViewedAt: m.myViewedAt,
    myAcknowledgedAt: m.myAcknowledgedAt,
    recipients: const [],
    replies: [
      CommReply(
        body: demoParentReply,
        author: 'Ngozi Okafor',
        mine: true,
        fromStaff: false,
        createdAt: DateTime.now(),
      ),
    ],
  );
}

// --- Rope Pull: a scripted match in the real arena ------------------------------

class _RopeDemo extends StatefulWidget {
  const _RopeDemo();

  @override
  State<_RopeDemo> createState() => _RopeDemoState();
}

class _RopeDemoState extends State<_RopeDemo>
    with SingleTickerProviderStateMixin {
  final _c = RopeArenaController();
  // Driven by the animation clock (not timers), so a frame-by-frame recording
  // plays the match at true speed.
  late final Ticker _ticker;
  int _score = 0;
  int _round = 0;
  // Teal edges ahead, Indigo fights back, Teal wins.
  static const _script = [1, 1, -1, 1, -1, 1, 1, 1];
  static const _every = Duration(milliseconds: 1300);

  @override
  void initState() {
    super.initState();
    _c.applyState(
      position: 0,
      phase: RopePhase.playing,
      indigoScore: 0,
      tealScore: 0,
      snap: true,
    );
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    while (_round < _script.length && elapsed >= _every * (_round + 1)) {
      final step = _script[_round++];
      _score += step;
      final team = step < 0 ? RopeTeam.indigo : RopeTeam.teal;
      _c.feedback(team, correct: true);
      final done = _score.abs() >= 4;
      _c.applyState(
        position: _score / 4,
        phase: done ? RopePhase.finished : RopePhase.playing,
        winner: done ? (_score < 0 ? RopeTeam.indigo : RopeTeam.teal) : null,
        indigoScore: _script.take(_round).where((s) => s < 0).length,
        tealScore: _script.take(_round).where((s) => s > 0).length,
      );
      if (done) {
        _ticker.stop();
        return;
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF20213B),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: RopePullKitScene(controller: _c)),
    ),
  );
}

// --- App -----------------------------------------------------------------------

SupabaseAuthController _account(
  UserRole? role,
  String name, {
  required bool signedIn,
}) {
  final c = SupabaseAuthController();
  c.isLoading = false;
  c.isBootstrapping = false;
  c.isAuthenticated = signedIn;
  c.onboardingComplete = signedIn;
  c.profileReady = signedIn;
  c.role = role;
  c.displayName = name;
  c.avatarEmoji = role == UserRole.student ? '🦊' : '🙂';
  c.xp = 1240;
  c.level = 3;
  c.streakDays = 12;
  c.lessonsCompleted = 23;
  c.minutesLearned = 340;
  return c;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final view = Uri.base.queryParameters['view'] ?? '/';
  final first = view.split('/').where((p) => p.isNotEmpty).firstOrNull ?? '';
  final (role, name) = switch (first) {
    'teacher' => (UserRole.teacher, 'Funmi Adeyemi'),
    'school' => (UserRole.teacher, 'Chidi Okoro'),
    'parent' => (UserRole.parent, 'Ngozi Okafor'),
    'student' => (UserRole.student, 'Tomi'),
    _ => (null, ''),
  };
  final onboarding = first == 'onboarding';
  final signedIn = role != null || onboarding;
  if (view == '/demo/rope') {
    runApp(
      MaterialApp(
        theme: AppTheme.light,
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: _RopeDemo()),
      ),
    );
    return;
  }

  // A stand-in server: the recorder answers these requests, so saving,
  // sending and acknowledging finish the way they do in the real app.
  await SupabaseService.instance.initialize(
    url: 'http://demo.kidversity.test',
    publishableKey: 'tutorial-demo',
  );

  runApp(
    ProviderScope(
      overrides: [
        authControllerProvider.overrideWith(
          (ref) =>
              _account(role, name, signedIn: signedIn)
                ..onboardingComplete = signedIn && !onboarding,
        ),
        roleProvider.overrideWith((ref) => role),
        mandarinCourseProvider.overrideWith(
          (ref) async => MandarinFoundationData.course,
        ),
        activeLiveTestProvider.overrideWith((ref) => Stream.value(null)),
        foundationCompletedLessonIdsProvider.overrideWith(
          (ref) async => {
            for (var i = 1; i <= 2; i++)
              'mfv1_l${i.toString().padLeft(2, '0')}',
          },
        ),
        myAssignmentsProvider.overrideWith(
          (ref) async => (
            assignments: [for (final a in _assignments) a.assignment],
            submissions: <String, AssignmentSubmission>{},
          ),
        ),
        myMistakeGroupsProvider.overrideWith((ref) async => const []),
        myMathsResultsProvider.overrideWith(
          (ref) async => [
            MathsResult(
              level: 3,
              correct: 9,
              total: 10,
              createdAt: _ago(days: 2),
            ),
            MathsResult(
              level: 4,
              correct: 8,
              total: 10,
              createdAt: _ago(hours: 5),
            ),
          ],
        ),
        myExamAttemptsProvider.overrideWith((ref) async => const []),
        paymentAccessProvider.overrideWith((ref) => Future.error('offline')),
        paymentCatalogProvider.overrideWith((ref) => Future.error('offline')),
        myProductsProvider.overrideWith((ref) async => Product.values.toSet()),
        userPreferencesProvider.overrideWith(
          (ref) async => const UserPreferences(),
        ),
        schoolOverviewProvider.overrideWith(
          (ref) async => _school(first == 'school' ? 'admin' : 'teacher'),
        ),
        schoolDirectoryProvider.overrideWith((ref) async => _directory),
        schoolAdminProvider.overrideWith((ref) async => _schoolAdmin),
        rosterProvider.overrideWith((ref) async => _roster),
        classBoardProvider.overrideWith(
          (ref) async => _board(teacher: role == UserRole.teacher),
        ),
        teacherClassInfoProvider.overrideWith(
          (ref) async => (id: _classId, name: 'JSS 2A', code: 'K7Q42M'),
        ),
        teacherRecentTestsProvider.overrideWith((ref) async => const []),
        foundationClassDashboardProvider.overrideWith(
          (ref) async => _dashboard,
        ),
        classAssignmentsProvider.overrideWith((ref) async => _assignments),
        familyOverviewProvider.overrideWith((ref) async => _family),
        familyCodeProvider.overrideWith((ref) async => 'FAM-8K2QD'),
        ropePullLadderProvider.overrideWith(
          (ref) async => [
            for (final (i, e) in [
              ('aisha', 9, 7),
              ('tomi', 8, 5),
              ('ada', 6, 4),
              ('dami', 4, 1),
            ].indexed)
              RopePullLadderEntry(
                userId: e.$1,
                displayName: _pupils
                    .firstWhere((p) => p.$1 == e.$1)
                    .$2
                    .split(' ')
                    .first,
                avatar: _pupils.firstWhere((p) => p.$1 == e.$1).$3,
                matches: e.$2,
                wins: e.$3,
                correct: e.$2 * 6 - i,
                isYou: e.$1 == 'tomi',
              ),
          ],
        ),
        ropePullSchoolPlayProvider.overrideWith(
          (ref) async => RopePullSchoolPlay.fromJson({
            'school_name': 'Pearls Garden School',
            'class_name': 'JSS 2A',
            'playmates': [
              for (final p in _pupils.where((p) => p.$1 != 'tomi'))
                {
                  'user_id': p.$1,
                  'display_name': p.$2.split(' ').first,
                  'avatar': p.$3,
                  'role': 'student',
                  'class_name': 'JSS 2A',
                  'same_class': true,
                },
            ],
            'matches': [],
          }),
        ),
        pastQuestionsCatalogProvider.overrideWith(
          (ref) => Future.error('offline'),
        ),
        classResultsProvider(
          _classId,
        ).overrideWith((ref) async => _classResults),
        for (final p in _pupils)
          pupilProfileProvider(p.$1).overrideWith(
            (ref) async =>
                _pupilProfile(p.$1, canEdit: role == UserRole.teacher),
          ),
        for (final p in _pupils)
          supportActionsProvider(
            p.$1,
          ).overrideWith((ref) async => _supportNow(p.$1, role)),
        // The pupil's own goals page asks for the signed-in user's id, which
        // the demo does not have: answer it as Tomi.
        pupilProfileProvider(
          '',
        ).overrideWith((ref) async => _pupilProfile('tomi', canEdit: false)),
        supportActionsProvider(
          '',
        ).overrideWith((ref) async => _supportNow('tomi', role)),
        scoreBatchesProvider(
          _classId,
        ).overrideWith((ref) async => _batchesNow()),
        classMessagesProvider(
          _classId,
        ).overrideWith((ref) async => _classMessagesNow()),
        commMessageProvider('m1').overrideWith(
          (ref) async =>
              role == UserRole.teacher ? _messageTeacher : _parentMessageNow(),
        ),
        commInboxProvider.overrideWith((ref) async => _inbox()),
      ],
      child: _App(view: view),
    ),
  );
}

class _App extends ConsumerStatefulWidget {
  final String view;

  const _App({required this.view});

  @override
  ConsumerState<_App> createState() => _AppState();
}

class _AppState extends ConsumerState<_App> {
  @override
  void initState() {
    super.initState();
    if (widget.view != '/') {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => ref.read(routerProvider).go(widget.view),
      );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Kidversity',
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    routerConfig: ref.watch(routerProvider),
  );
}
