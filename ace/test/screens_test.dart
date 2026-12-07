// Renders the assignment screens with canned data (shaped like the live
// server responses) at phone and desktop sizes. Any exception or layout
// overflow fails the test.
import 'package:ace_app/data/api.dart';
import 'package:ace_app/screens/lesson_screen.dart';
import 'package:ace_app/screens/task_screen.dart';
import 'package:ace_app/staff/assignment_detail_screen.dart';
import 'package:ace_app/staff/assignments_screen.dart';
import 'package:ace_app/staff/staff_ui.dart';
import 'package:ace_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _now = DateTime.now().toUtc();
String _at(Duration d) => _now.add(d).toIso8601String();

const _prompt =
    r'Solve $x^2 - 9x + 20 = 0$. Show each step of your working clearly.';

Map<String, dynamic> _assignment(String id, String state, {String? klass}) => {
  'id': id,
  'title': 'Quadratics check $id',
  'channel_id': 'as-mathematics',
  'stage': 'AS',
  'subject': 'Mathematics',
  'class': klass,
  'opens_at': _at(const Duration(days: -1)),
  'due_at': _at(const Duration(days: 2)),
  'time_limit': 30,
  'allow_late': false,
  'results_release': 'manual',
  'released': false,
  'state': state,
  'author': 'Funmi Adeyemi',
  'is_mine': true,
  'questions': 3,
  'max_marks': 6,
  'assigned': 4,
  'started': 3,
  'submitted': 2,
  'to_mark': 3,
  'average': 67,
  'created_at': _at(const Duration(days: -1)),
};

final _questions = [
  for (var i = 1; i <= 6; i++)
    {
      'id': 'q$i',
      'position': i,
      'max_marks': 2,
      'prompt': _prompt,
      'kind': i.isEven ? 'numeric' : 'constructed_response',
      'topic_ref': '1.$i',
      'topic_title': 'Solving quadratics',
      'answered': 2,
      'correct': 0,
      'checked': 0,
      'to_mark': i == 1 ? 1 : 0,
      'average': i == 1 ? null : 1.5,
    },
];

Map<String, dynamic> _student(
  String name,
  String state, {
  bool done = true,
}) => {
  'user_id': 'u-$name',
  'name': name,
  'state': state,
  'started_at': done ? _at(const Duration(hours: -2)) : null,
  'submitted_at': state == 'submitted' ? _at(const Duration(hours: -1)) : null,
  'deadline_at': null,
  'late': false,
  'submit_reason': state == 'submitted' ? 'student' : null,
  'score': state == 'submitted'
      ? {'awarded': 4, 'max': 12, 'pending': 1}
      : null,
  'cells': state == 'submitted'
      ? {
          for (final q in _questions)
            q['id']: {
              'attempt_id': 'a-${q['id']}',
              'status': 'not_auto_checked',
              'state': q['id'] == 'q1' ? 'needs_review' : 'teacher_marked',
              'awarded': q['id'] == 'q1' ? null : (q['position'] as int) % 3,
              'blank': q['id'] == 'q6',
            },
        }
      : {},
};

class FakeApi extends AceApi {
  @override
  Future<Map<String, dynamic>> staffOverview() async => {
    'role': 'teacher',
    'display_name': 'Funmi Adeyemi',
    'school': {'name': 'Oxbridge (pilot)'},
    'counts': {'to_mark': 3},
    'channels': [
      {'id': 'as-mathematics', 'stage': 'AS', 'subject': 'Mathematics'},
    ],
  };

  @override
  Future<List<Map<String, dynamic>>> assignments() async => [
    _assignment('a1', 'open', klass: 'AS Maths – Set 1'),
    _assignment('a2', 'scheduled'),
    _assignment('a3', 'closed', klass: 'AS Maths – Set 2'),
  ];

  @override
  Future<List<Map<String, dynamic>>> quizzes() async => [
    for (var i = 0; i < 3; i++)
      {
        'id': 'z$i',
        'title': 'Quadratics and the discriminant, part $i',
        'channel_id': 'as-mathematics',
        'stage': 'AS',
        'subject': 'Mathematics',
        'questions': 8,
        'max_marks': 20,
        'assigned': i,
        'author': 'Funmi Adeyemi',
        'is_mine': i != 1,
        'updated_at': _at(const Duration(hours: -5)),
      },
  ];

  @override
  Future<List<Map<String, dynamic>>> classes() async => [
    {
      'id': 'k1',
      'name': 'AS Maths – Set 1',
      'channel_id': 'as-mathematics',
      'stage': 'AS',
      'subject': 'Mathematics',
      'teacher': 'Funmi Adeyemi',
      'is_mine': true,
      'students': 24,
      'covered': 5,
    },
  ];

  @override
  Future<Map<String, dynamic>> assignmentDetail(String id) async => {
    ..._assignment(id, 'open'),
    'instructions': 'Show all working. Calculators allowed.',
    'quiz_id': 'z1',
    'class': {'id': 'k1', 'name': 'AS Maths – Set 1'},
    'allow_calculator': true,
    'shuffle': true,
    'released_at': null,
    'closed_at': null,
    'server_now': _now.toIso8601String(),
    'questions': _questions,
    'students': [
      _student('Amara Okafor', 'submitted'),
      _student('Tunde Bello', 'in_progress'),
      _student('Zainab Yusuf', 'open', done: false),
      _student('David Mensah with a much longer name', 'missed', done: false),
    ],
  };

  Map<String, dynamic> task(String state) => {
    'id': 't1',
    'title': 'Quadratics check',
    'subject': 'Mathematics',
    'stage': 'AS',
    'opens_at': _at(const Duration(days: -1)),
    'due_at': _at(const Duration(days: 1)),
    'time_limit': 30,
    'allow_late': false,
    'allow_calculator': true,
    'questions': 3,
    'max_marks': 6,
    'state': state,
    'started_at': null,
    'deadline_at': state == 'in_progress'
        ? _at(const Duration(minutes: 20))
        : null,
    'submitted_at': state == 'submitted'
        ? _at(const Duration(hours: -1))
        : null,
    'late': false,
    'released': state == 'submitted',
    'results_release': 'after_submit',
    'score': state == 'submitted'
        ? {'awarded': 3, 'max': 6, 'pending': 1}
        : null,
  };

  String taskState = 'open';

  @override
  Future<List<Map<String, dynamic>>> myTasks() async => [
    task(taskState),
    {...task('upcoming'), 'id': 't2', 'title': 'Next week'},
    {...task('submitted'), 'id': 't3', 'title': 'Last week'},
  ];

  @override
  Future<Map<String, dynamic>> openAssignment(String id) async => {
    'id': id,
    'title': 'Quadratics check',
    'instructions': null,
    'started_at': _at(const Duration(minutes: -10)),
    'deadline_at': _at(const Duration(minutes: 20)),
    'server_now': _now.toIso8601String(),
    'allow_calculator': true,
    'answers': {
      'q1': {'working_text': 'x^2 - 9x + 20 = 0', 'final_answer': 4},
    },
    'saved_at': _at(const Duration(minutes: -1)),
    'questions': [
      {
        'id': 'q1',
        'kind': 'numeric',
        'prompt_markdown': _prompt,
        'parts': [],
        'options': null,
        'max_marks': 2,
        'answer_unit': null,
      },
      {
        'id': 'q2',
        'kind': 'multiple_choice',
        'prompt_markdown': r'Which is the discriminant of $x^2+x+1$?',
        'parts': [],
        'options': [r'$-3$', r'$1$', r'$5$'],
        'max_marks': 1,
        'answer_unit': null,
      },
      {
        'id': 'q3',
        'kind': 'constructed_response',
        'prompt_markdown': 'Prove the result.',
        'parts': [
          {'label': 'a', 'prompt_markdown': 'State the lemma.', 'marks': 1},
          {'label': 'b', 'prompt_markdown': 'Finish the proof.', 'marks': 2},
        ],
        'options': null,
        'max_marks': 3,
        'answer_unit': null,
      },
    ],
  };

  String? submittedOption;

  @override
  Future<Map<String, dynamic>> submit({
    required String questionId,
    num? finalAnswer,
    String? unit,
    String? working,
    String? option,
  }) async {
    submittedOption = option;
    return {
      'attempt_id': 'at1',
      'attempt_no': 1,
      'final_answer_status': option == 'D' ? 'option_match' : 'option_wrong',
      'marking_state': 'final_answer_checked',
      'feedback': {
        'correct_answer': 'D. 3.333 %',
        'worked_solution': ['Divide 0.1 by 3.0.', 'Multiply by 100.'],
        'max_marks': 1,
      },
    };
  }

  @override
  Future<Map<String, dynamic>> saveAnswers(
    String id,
    Map<String, dynamic> answers,
  ) async => {'status': 'saved', 'saved_at': _now.toIso8601String()};

  @override
  Future<Map<String, dynamic>> assignmentResult(String id) async => {
    'id': id,
    'title': 'Quadratics check',
    'subject': 'Mathematics',
    'stage': 'AS',
    'state': 'submitted',
    'submitted_at': _at(const Duration(hours: -1)),
    'submit_reason': 'time_up',
    'late': false,
    'due_at': _at(const Duration(days: 1)),
    'results_release': 'after_submit',
    'released': true,
    'score': {'awarded': 3, 'max': 6, 'pending': 1},
    'questions': [
      {
        'id': 'q1',
        'kind': 'numeric',
        'prompt_markdown': _prompt,
        'options': null,
        'max_marks': 2,
        'answer_unit': null,
        'response': {'final_answer': 4, 'working_text': '(x-4)(x-5)=0'},
        'status': 'not_auto_checked',
        'state': 'teacher_marked',
        'awarded': 2,
        'review': {'comment': 'Nicely set out.', 'by': 'Funmi Adeyemi'},
        'key': {
          'answer': 'x=4 or x=5.',
          'worked_solution': ['Factor as (x-4)(x-5)=0.', 'Hence x=4 or x=5.'],
        },
      },
      {
        'id': 'q2',
        'kind': 'multiple_choice',
        'prompt_markdown': 'Pick one.',
        'options': ['A thing', 'Another'],
        'max_marks': 1,
        'response': {'option': 'B'},
        'status': 'option_wrong',
        'state': 'final_answer_checked',
        'awarded': 0,
        'key': {'correct_option': 'A', 'worked_solution': []},
      },
      {
        'id': 'q3',
        'kind': 'constructed_response',
        'prompt_markdown': 'Prove it.',
        'options': null,
        'max_marks': 3,
        'response': {},
        'state': 'needs_review',
        'awarded': null,
        'key': null,
      },
    ],
  };
}

late FakeApi api;

class _MemoryStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}

Future<void> _show(
  WidgetTester tester,
  Widget child, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: Ace.theme(), home: child));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

/// Swap the screen out so its timers are cancelled before the test ends.
Future<void> _done(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

const _phone = Size(390, 844);
const _desktop = Size(1440, 900);

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    TestWidgetsFlutterBinding.ensureInitialized();
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      publishableKey: 'test',
      authOptions: FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
        detectSessionInUri: false,
        pkceAsyncStorage: _MemoryStorage(),
      ),
    );
  });

  setUp(() {
    api = FakeApi();
    AceApi.instance = api;
    StaffSession.clear();
  });

  for (final (name, size) in [('phone', _phone), ('desktop', _desktop)]) {
    group(name, () {
      for (final tab in ['assignments', 'quizzes', 'classes']) {
        testWidgets('assignments screen, $tab tab', (tester) async {
          await _show(tester, AssignmentsScreen(tab: tab), size: size);
          expect(find.text('Assignments'), findsWidgets);
          if (tab == 'assignments') {
            expect(find.text('Open now · 1'), findsOneWidget);
            expect(find.textContaining('2 of 4 handed in'), findsWidgets);
          }
          if (tab == 'quizzes') {
            expect(find.text('Assign'), findsNWidgets(3));
          }
          await _done(tester);
        });
      }

      testWidgets('assignment detail', (tester) async {
        await _show(
          tester,
          const AssignmentDetailScreen(assignmentId: 'a1'),
          size: size,
        );
        expect(find.text('Results by student'), findsOneWidget);
        expect(find.text('Handed in'), findsWidgets);
        expect(find.text('4/12'), findsOneWidget);
        expect(find.text('How each question went'), findsOneWidget);
        await _done(tester);
      });

      testWidgets('task intro', (tester) async {
        api.taskState = 'open';
        await _show(tester, const TaskScreen(assignmentId: 't1'), size: size);
        expect(find.text('Before you start'), findsOneWidget);
        expect(find.textContaining('Start the 30 min timer'), findsOneWidget);
        await _done(tester);
      });

      testWidgets('task sitting: resume, answer, navigate', (tester) async {
        api.taskState = 'in_progress';
        await _show(tester, const TaskScreen(assignmentId: 't1'), size: size);
        expect(find.text('Question 1 of 3'), findsOneWidget);
        expect(find.text('Hand in'), findsOneWidget);
        // The saved final answer is restored.
        expect(find.text('4'), findsWidgets);
        await tester.tap(find.text('Next'));
        await tester.pump();
        expect(find.text('Question 2 of 3'), findsOneWidget);
        await tester.tap(find.text('B'));
        await tester.pump();
        await tester.tap(find.text('Next'));
        await tester.pump();
        expect(find.text('(a) State the lemma.  [1]'), findsOneWidget);
        expect(find.textContaining('and in'), findsWidgets);
        await tester.pump(const Duration(seconds: 3));
        await _done(tester);
      });

      testWidgets('task result, released', (tester) async {
        api.taskState = 'submitted';
        await _show(tester, const TaskScreen(assignmentId: 't1'), size: size);
        expect(find.textContaining('when time ran out'), findsOneWidget);
        expect(find.text('2/2'), findsOneWidget);
        expect(find.text('Being marked'), findsOneWidget);
        expect(find.text('Nicely set out.'), findsOneWidget);
        await _done(tester);
      });

      testWidgets('practice multiple choice', (tester) async {
        await _show(
          tester,
          const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: QuestionCard(
                number: 1,
                color: Ace.physics,
                question: {
                  'id': 'ACE26-P01-S01-02-MC',
                  'kind': 'multiple_choice',
                  'prompt_markdown':
                      'A time is (3.0 ± 0.1) s. Find the percentage uncertainty.',
                  'options': [
                    {'label': 'A', 'text': '9.999 %'},
                    {'label': 'B', 'text': '1.667 %'},
                    {'label': 'C', 'text': '6.666 %'},
                    {'label': 'D', 'text': '3.333 %'},
                  ],
                  'max_marks': 1,
                  'attempts': 0,
                },
              ),
            ),
          ),
          size: size,
        );
        // No working box for multiple choice; Check is off until a pick.
        expect(find.text('Working'), findsNothing);
        await tester.tap(find.text('3.333 %'));
        await tester.pump();
        await tester.tap(find.text('Check answer'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(api.submittedOption, 'D');
        expect(find.text('Correct.'), findsOneWidget);
        expect(find.textContaining('Method marks'), findsNothing);
        await _done(tester);
      });

      testWidgets('home task list', (tester) async {
        final tasks = await api.myTasks();
        await _show(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TasksSection(tasks: tasks),
            ),
          ),
          size: size,
        );
        expect(find.text('To do'), findsOneWidget);
        expect(find.text('Coming up'), findsOneWidget);
        expect(find.text('Results ready'), findsOneWidget);
        await _done(tester);
      });
    });
  }
}
