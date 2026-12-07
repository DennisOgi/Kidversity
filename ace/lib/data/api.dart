import 'package:supabase_flutter/supabase_flutter.dart';

/// Every ACE read and write goes through checked server functions. The app
/// never reads answer keys: a question's answer and worked solution only
/// arrive in the response to a submitted practice attempt.
class AceApi {
  AceApi();

  /// Swappable for previews and tests.
  static AceApi instance = AceApi();

  SupabaseClient get _db => Supabase.instance.client;

  Future<Map<String, dynamic>> _rpc(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final raw = await _db.rpc(fn, params: params);
    return Map<String, dynamic>.from(raw as Map);
  }

  Future<Map<String, dynamic>> me() => _rpc('ace_me');

  Future<Map<String, dynamic>> joinSchool(String code) =>
      _rpc('ace_join_school', {'p_code': code});

  Future<Map<String, dynamic>> channel(String id) =>
      _rpc('ace_channel', {'p_channel': id});

  Future<Map<String, dynamic>> lesson(String id) =>
      _rpc('ace_lesson', {'p_lesson': id});

  Future<Map<String, dynamic>> progress(String channelId) =>
      _rpc('ace_progress', {'p_channel': channelId});

  Future<Map<String, dynamic>> submit({
    required String questionId,
    num? finalAnswer,
    String? unit,
    String? working,
    String? option,
  }) => _rpc('ace_submit_attempt', {
    'p_question': questionId,
    'p_mode': 'practice',
    'p_response': {
      'final_answer': ?finalAnswer,
      if (unit != null && unit.trim().isNotEmpty) 'unit': unit.trim(),
      if (working != null && working.trim().isNotEmpty)
        'working_text': working.trim(),
      'option': ?option,
    },
  });

  /// Teacher marks and comments on the learner's work in one lesson,
  /// keyed by question id.
  Future<Map<String, dynamic>> myReviews(String lessonId) =>
      _rpc('ace_my_reviews', {'p_lesson': lessonId});

  // Staff ------------------------------------------------------------------

  Future<Map<String, dynamic>> staffOverview() => _rpc('ace_staff_overview');

  Future<List<Map<String, dynamic>>> _list(
    String fn, [
    Map<String, dynamic>? params,
  ]) async {
    final raw = await _db.rpc(fn, params: params);
    return [
      for (final r in (raw as List? ?? const []))
        Map<String, dynamic>.from(r as Map),
    ];
  }

  Future<List<Map<String, dynamic>>> reviewQueue({
    String state = 'needs_review',
    String? channel,
  }) => _list('ace_review_queue', {'p_state': state, 'p_channel': channel});

  Future<Map<String, dynamic>> attemptDetail(String attemptId) =>
      _rpc('ace_attempt_detail', {'p_attempt': attemptId});

  Future<Map<String, dynamic>> markAttempt({
    required String attemptId,
    required num marks,
    List<Map<String, dynamic>> criteria = const [],
    String? comment,
  }) => _rpc('ace_mark_attempt', {
    'p_attempt': attemptId,
    'p_marks': marks,
    'p_criteria': criteria,
    'p_comment': comment,
  });

  Future<Map<String, dynamic>> classProgress(String channelId) =>
      _rpc('ace_class_progress', {'p_channel': channelId});

  Future<Map<String, dynamic>> studentDetail(String userId) =>
      _rpc('ace_student_detail', {'p_student': userId});

  Future<List<Map<String, dynamic>>> schoolPeople() =>
      _list('ace_school_people');

  Future<void> setMemberRole(String userId, String role) => _db.rpc(
    'ace_set_member_role',
    params: {'p_user': userId, 'p_role': role},
  );

  Future<void> removeMember(String userId) =>
      _db.rpc('ace_remove_member', params: {'p_user': userId});

  Future<String> newJoinCode() async =>
      (await _db.rpc('ace_new_join_code')) as String;

  // Classes ------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> classes() => _list('ace_classes');

  Future<Map<String, dynamic>> classDetail(String id) =>
      _rpc('ace_class', {'p_class': id});

  Future<String> saveClass({
    String? id,
    required String name,
    required String channelId,
    required List<String> members,
  }) async =>
      (await _db.rpc(
            'ace_save_class',
            params: {
              'p_class': id,
              'p_name': name,
              'p_channel': channelId,
              'p_members': members,
            },
          ))
          as String;

  Future<void> deleteClass(String id) =>
      _db.rpc('ace_delete_class', params: {'p_class': id});

  Future<int> setClassTopics(String classId, List<String> topics) async =>
      ((await _db.rpc(
                'ace_set_class_topics',
                params: {'p_class': classId, 'p_topics': topics},
              ))
              as num)
          .toInt();

  // Question bank and quizzes -------------------------------------------------

  Future<List<Map<String, dynamic>>> bankTopics(String channelId) =>
      _list('ace_bank_topics', {'p_channel': channelId});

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
  }) => _rpc('ace_question_bank', {
    'p_channel': channelId,
    'p_topics': topics,
    'p_subtopics': subtopics,
    'p_kinds': kinds,
    'p_difficulty': difficulty,
    'p_source': source,
    'p_search': search,
    'p_class': classId,
    'p_hide_assigned': hideAssigned,
    'p_limit': limit,
    'p_offset': offset,
  });

  Future<Map<String, dynamic>> bankQuestion(String id) =>
      _rpc('ace_bank_question', {'p_question': id});

  Future<List<Map<String, dynamic>>> quizzes() => _list('ace_quizzes');

  Future<Map<String, dynamic>> quiz(String id) =>
      _rpc('ace_quiz', {'p_quiz': id});

  Future<String> saveQuiz({
    String? id,
    required String channelId,
    required String title,
    String? instructions,
    required List<String> questionIds,
  }) async =>
      (await _db.rpc(
            'ace_save_quiz',
            params: {
              'p_quiz': id,
              'p_channel': channelId,
              'p_title': title,
              'p_instructions': instructions,
              'p_questions': questionIds,
            },
          ))
          as String;

  Future<void> deleteQuiz(String id) =>
      _db.rpc('ace_delete_quiz', params: {'p_quiz': id});

  // Assignments (staff) -------------------------------------------------------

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
  }) async =>
      (await _db.rpc(
            'ace_assign_quiz',
            params: {
              'p_quiz': quizId,
              'p_class': classId,
              'p_students': students,
              'p_opens_at': opensAt?.toUtc().toIso8601String(),
              'p_due_at': dueAt?.toUtc().toIso8601String(),
              'p_time_limit': timeLimitMinutes,
              'p_allow_late': allowLate,
              'p_allow_calculator': allowCalculator,
              'p_shuffle': shuffle,
              'p_results_release': resultsRelease,
              'p_title': title,
            },
          ))
          as String;

  Future<List<Map<String, dynamic>>> assignments() => _list('ace_assignments');

  Future<Map<String, dynamic>> assignmentDetail(String id) =>
      _rpc('ace_assignment_detail', {'p_assignment': id});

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
  }) => _db.rpc(
    'ace_update_assignment',
    params: {
      'p_assignment': id,
      'p_due_at': dueAt?.toUtc().toIso8601String(),
      'p_clear_due': clearDue,
      'p_allow_late': allowLate,
      'p_results_release': resultsRelease,
      'p_release_now': releaseNow,
      'p_close_now': closeNow,
      'p_reopen': reopen,
      'p_add_students': addStudents,
    },
  );

  Future<void> deleteAssignment(String id) =>
      _db.rpc('ace_delete_assignment', params: {'p_assignment': id});

  // Assignments (learners) ----------------------------------------------------

  Future<List<Map<String, dynamic>>> myTasks() => _list('ace_my_tasks');

  Future<Map<String, dynamic>> openAssignment(String id) =>
      _rpc('ace_open_assignment', {'p_assignment': id});

  Future<Map<String, dynamic>> saveAnswers(
    String id,
    Map<String, dynamic> answers,
  ) => _rpc('ace_save_assignment_answers', {
    'p_assignment': id,
    'p_answers': answers,
  });

  Future<Map<String, dynamic>> submitAssignment(
    String id,
    Map<String, dynamic> answers,
  ) =>
      _rpc('ace_submit_assignment', {'p_assignment': id, 'p_answers': answers});

  Future<Map<String, dynamic>> assignmentResult(String id) =>
      _rpc('ace_assignment_result', {'p_assignment': id});

  /// Plain words for server error codes.
  static String message(Object error) {
    final text = '$error';
    const codes = {
      'EMPTY_QUIZ': 'Add at least one question first.',
      'TOO_MANY_QUESTIONS': 'A quiz can hold up to 100 questions.',
      'DUPLICATE_QUESTION': 'A question is in the quiz twice.',
      'QUESTION_UNAVAILABLE':
          'A question in this quiz is no longer available. Remove it and try again.',
      'INVALID_TITLE': 'Give it a title (up to 120 characters).',
      'INVALID_NAME': 'Give the class a name (up to 80 characters).',
      'INVALID_DATES':
          'The due time must be in the future and after the start time.',
      'DUE_REQUIRED': 'Set a due time to release results after it.',
      'INVALID_TIME_LIMIT': 'Time limits run from 1 to 600 minutes.',
      'NO_STUDENTS': 'Choose a class with students in it, or pick students.',
      'HAS_SUBMISSIONS':
          'Students have already started this. Close it instead of deleting.',
      'ALREADY_SUBMITTED': 'You have already handed this in.',
      'NOT_OPEN': 'This task has not opened yet.',
      'CLOSED': 'This task has closed.',
      'NOT_STARTED': 'Open the task to start it first.',
      'IN_TASK':
          'This question is in a task your teacher has set. Hand that in '
          'first, then practise it here.',
    };
    for (final e in codes.entries) {
      if (text.contains(e.key)) return e.value;
    }
    if (text.contains('NOT_STAFF')) return 'This area is for teachers.';
    if (text.contains('NOT_ADMIN')) {
      return 'Only a school admin can do that.';
    }
    if (text.contains('INVALID_MARKS')) {
      return 'Marks must be between 0 and the question total.';
    }
    if (text.contains('CANNOT_CHANGE_SELF')) {
      return 'You cannot change your own role or remove yourself.';
    }
    if (text.contains('INVALID_CODE')) {
      return 'That school code was not recognised. Check it with your teacher.';
    }
    if (text.contains('NOT_FOUND') || text.contains('NOT_AUTHORIZED')) {
      return 'This is not available to your school.';
    }
    if (text.contains('NOT_AUTHENTICATED')) return 'Please sign in again.';
    if (text.contains('INVALID_RESPONSE')) return 'That answer is too long.';
    return 'Something went wrong. Check your connection and try again.';
  }
}
