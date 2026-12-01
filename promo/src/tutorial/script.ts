// The narration, beat by beat, for all four tutorial videos.
//
// A beat is one narration line (one audio file) and what is on screen while
// it plays. Clip beats play a stretch of a real recording of the app, from
// the beat's mark in that recording to the next beat mark (or the end).
// Edit the words here, then run `npm run tutorial:sync` to rebuild the
// recording script, captions and placeholder voice.

export type Role = 'all' | 'student' | 'teacher' | 'parent' | 'ace' | 'aceStaff';

export type Visual =
  | { kind: 'clip'; clip: string; mark: string }
  | { kind: 'intro' }
  | { kind: 'roles'; highlight: Role[] }
  | { kind: 'agenda'; items: string[] }
  | { kind: 'montage' }
  | { kind: 'diagram'; step: 1 | 2 | 3 | 4 }
  | { kind: 'outro'; step: 1 | 2 }
  | { kind: 'aceIntro' }
  | { kind: 'aceOutro' };

export type Beat = { id: string; text: string; visual: Visual };

export type Chapter = {
  title: string;
  promise: string;
  role: Role;
  beats: Beat[];
};

export type Video = {
  id: string;
  title: string;
  role: Role;
  chapters: Chapter[];
};

const clip = (clip: string, mark: string): Visual => ({ kind: 'clip', clip, mark });

// --- Shared beats --------------------------------------------------------------

const browser: Beat = {
  id: 'browser',
  text: "Kidversity runs in your web browser, on a phone, tablet or computer. There's nothing to install. Just go to kidversity dot app.",
  visual: clip('landing', 'start-browser'),
};
const account: Beat = {
  id: 'account',
  text: 'New here? Choose Create account, and enter your name, email and a password. Already have an account? Use Sign in.',
  visual: clip('landing', 'start-account'),
};

const studentBeats: Beat[] = [
  {
    id: 'student-home',
    text: "This is a student's home. At the top is the next step, along with their level, XP and daily streak.",
    visual: clip('student_home', 'student-home'),
  },
  {
    id: 'student-today',
    text: 'Under Today is the work the teacher has set, with due dates, so students always know what comes first. Tap Start to begin.',
    visual: clip('student_home', 'student-today'),
  },
  {
    id: 'student-lesson',
    text: 'Lessons open one at a time. Each one warms up words you already know, then you look, listen and practise, and finish with a short quest.',
    visual: clip('student_lesson', 'student-lesson'),
  },
  {
    id: 'student-labs',
    text: 'Practice holds short review rounds and Labs: experiments where you change one thing and watch what happens.',
    visual: clip('student_labs', 'student-practice'),
  },
  {
    id: 'student-maths',
    text: 'Mental maths has twenty levels. Get nine of twelve sums right, and the next level opens.',
    visual: clip('student_maths', 'student-maths'),
  },
  {
    id: 'student-play',
    text: 'Play is Rope Pull, a team game. Start a quick match, join a friend with a code, or challenge a classmate.',
    visual: clip('rope_hub', 'student-play'),
  },
  {
    id: 'student-rope',
    text: 'Every right answer pulls the rope towards your team.',
    visual: clip('rope_arena', 'student-rope'),
  },
  {
    id: 'student-me',
    text: 'On Me, students see their class and progress, and link a parent by typing in the family code.',
    visual: clip('student_me', 'student-me'),
  },
  {
    id: 'student-goals',
    text: 'And My school goals shows the target the teacher has set in each subject, next to the latest school score.',
    visual: clip('student_goals', 'student-goals'),
  },
];

const teacherBeats: Beat[] = [
  {
    id: 'teacher-home',
    text: 'Teachers start with a summary of the day: the class join code, who learned this week, and how much work is in. Needs attention names the pupils to check on, and why.',
    visual: clip('teacher_home', 'teacher-home'),
  },
  {
    id: 'teacher-assign',
    text: 'To set work, open Assign. Choose a Mandarin lesson or a maths level, and add a due date if you like. It appears first on every student\'s home.',
    visual: clip('teacher_assign', 'teacher-assign'),
  },
  {
    id: 'teacher-live',
    text: 'Live runs a timed quiz in class. Start a ready-made check, or write your own questions. Students get a banner and join straight away.',
    visual: clip('teacher_live', 'teacher-live'),
  },
  {
    id: 'teacher-results',
    text: "Results is where goals live. For every pupil, it shows the latest official score against your target in each subject, and flags who needs support.",
    visual: clip('teacher_results', 'teacher-results'),
  },
  {
    id: 'teacher-profile',
    text: "Open a profile to set targets and add scores. Kidversity shows where the pupil started, how much they've grown, and how far they are from the goal.",
    visual: clip('teacher_results', 'teacher-profile'),
  },
  {
    id: 'teacher-support',
    text: "Below that, plan support actions: what will happen, who's doing it, and by when. Choose whether the family can see it, then mark it done with the outcome.",
    visual: clip('teacher_support', 'teacher-support'),
  },
  {
    id: 'teacher-upload',
    text: 'After a test, upload the whole class at once. Download the template, fill it in Excel or Google Sheets, and upload it. Kidversity checks every row before anything is saved.',
    visual: clip('teacher_upload', 'teacher-upload'),
  },
  {
    id: 'teacher-messages',
    text: 'Then there\'s the Communication Book. Send an announcement to the whole class, or a private update to one family, and ask parents to acknowledge it.',
    visual: clip('teacher_messages', 'teacher-messages'),
  },
  {
    id: 'teacher-receipts',
    text: 'Open any message to see exactly who has viewed it and who has acknowledged it, and to read their replies.',
    visual: clip('teacher_messages', 'teacher-receipts'),
  },
];

const parentBeats: Beat[] = [
  {
    id: 'parent-family',
    text: "Parents start on their Family page. It shows each child's streak, time spent learning, and where they are in every subject. With more than one child, just switch between them.",
    visual: clip('parent_family', 'parent-family'),
  },
  {
    id: 'parent-goals',
    text: 'Goals and school results shows the targets the teacher has set, the latest school scores, and the support the school has shared.',
    visual: clip('parent_goals', 'parent-goals'),
  },
  {
    id: 'parent-messages',
    text: "Messages from school arrive here. When a teacher asks, tap Acknowledge so they know you've read it.",
    visual: clip('parent_messages', 'parent-messages'),
  },
  {
    id: 'parent-reply',
    text: 'You can also reply with a question. Only the teacher sees your reply.',
    visual: clip('parent_messages', 'parent-reply'),
  },
];

const diagramBeats: Beat[] = [
  {
    id: 'together-codes',
    text: "Here's how it all fits together. The class code links students to their teacher. The family code links parents to their child.",
    visual: { kind: 'diagram', step: 1 },
  },
  {
    id: 'together-work',
    text: 'Work the teacher sets appears for students, and their progress flows back.',
    visual: { kind: 'diagram', step: 2 },
  },
  {
    id: 'together-goals',
    text: 'Targets and school scores are shared with the student and their parents.',
    visual: { kind: 'diagram', step: 3 },
  },
  {
    id: 'together-messages',
    text: 'Messages go to families, and their acknowledgements and replies come back to the teacher.',
    visual: { kind: 'diagram', step: 4 },
  },
];

// --- Videos ----------------------------------------------------------------------

export const main: Video = {
  id: 'main',
  title: 'Kidversity: the complete tour',
  role: 'all',
  chapters: [
    {
      title: 'Welcome',
      promise: 'One place for learning, at school and at home',
      role: 'all',
      beats: [
        { id: 'welcome', text: 'Welcome to Kidversity.', visual: { kind: 'intro' } },
        {
          id: 'welcome-students',
          text: 'Kidversity brings school learning into one place. Students learn and practise through lessons, experiments and games.',
          visual: { kind: 'roles', highlight: ['student'] },
        },
        {
          id: 'welcome-others',
          text: "Teachers set the work, follow every pupil's progress and keep families informed. And parents can see how their child is doing, and hear from school, without chasing anyone.",
          visual: { kind: 'roles', highlight: ['teacher', 'parent'] },
        },
        {
          id: 'welcome-agenda',
          text: "In the next few minutes, you'll see how to get started, and how each of you will use Kidversity day to day.",
          visual: { kind: 'agenda', items: ['Getting started', 'For students', 'For teachers', 'For parents', 'How it fits together'] },
        },
      ],
    },
    {
      title: 'Getting started',
      promise: 'Open it, create an account, and you are in',
      role: 'all',
      beats: [
        browser,
        account,
        {
          id: 'setup-role',
          text: "Next comes a short setup. First, tell Kidversity who you are: a student, a teacher, a school leader or a parent. That decides which home you'll see.",
          visual: clip('onboarding', 'start-role'),
        },
        {
          id: 'setup-codes',
          text: "Two codes connect everyone. A teacher's class has a class code, and students type it in to join. A parent gets a family code, and their child types it in to link the two accounts. Both can be added later, too.",
          visual: clip('onboarding', 'start-codes'),
        },
        {
          id: 'setup-homes',
          text: "Once setup is done, everyone lands on a home built for them. Let's look at each one.",
          visual: { kind: 'montage' },
        },
      ],
    },
    { title: 'For students', promise: 'Learn, practise, play, and see your goals', role: 'student', beats: studentBeats },
    { title: 'For teachers', promise: 'Set work, track goals, and keep families informed', role: 'teacher', beats: teacherBeats },
    { title: 'For parents', promise: 'Follow your child and hear from school', role: 'parent', beats: parentBeats },
    { title: 'How it fits together', promise: 'Three homes, one connected picture', role: 'all', beats: diagramBeats },
    {
      title: 'Get started',
      promise: 'kidversity.app',
      role: 'all',
      beats: [
        {
          id: 'close-value',
          text: "That's Kidversity: learning that feels like play, a clear view for teachers, and parents kept in the loop.",
          visual: { kind: 'outro', step: 1 },
        },
        {
          id: 'close-start',
          text: 'Visit kidversity dot app to create your account. And if your school uses Kidversity, ask your teacher for your class code.',
          visual: { kind: 'outro', step: 2 },
        },
      ],
    },
  ],
};

export const student: Video = {
  id: 'student',
  title: 'Kidversity for students',
  role: 'student',
  chapters: [
    {
      title: 'Getting started',
      promise: 'Join your class in a minute',
      role: 'student',
      beats: [
        {
          id: 'hello',
          text: "Hi! Here's a quick guide to Kidversity for students: how to join your class, and how to find your way around.",
          visual: { kind: 'roles', highlight: ['student'] },
        },
        browser,
        account,
        {
          id: 'setup-student',
          text: "Then choose I'm a Student, pick your name and a profile icon, and type in the class code from your teacher. If your parent gave you a family code, type that in too.",
          visual: clip('onboarding', 'start-role'),
        },
        {
          id: 'setup-student-codes',
          text: "Don't have the codes yet? That's fine. You can add them later from your Me page.",
          visual: clip('onboarding', 'start-codes'),
        },
      ],
    },
    { title: 'Your Kidversity', promise: 'Learn, practise, play, and see your goals', role: 'student', beats: studentBeats },
    {
      title: 'Get started',
      promise: 'kidversity.app',
      role: 'student',
      beats: [
        {
          id: 'student-close',
          text: "That's it. Check Today first, keep your streak going, and have fun. See you on Kidversity!",
          visual: { kind: 'outro', step: 2 },
        },
      ],
    },
  ],
};

export const teacher: Video = {
  id: 'teacher',
  title: 'Kidversity for teachers',
  role: 'teacher',
  chapters: [
    {
      title: 'Getting started',
      promise: 'Your class, ready in a minute',
      role: 'teacher',
      beats: [
        {
          id: 'hello',
          text: 'This guide shows teachers how to set up a class on Kidversity, and how to use it to set work, track goals, and keep families informed.',
          visual: { kind: 'roles', highlight: ['teacher'] },
        },
        browser,
        account,
        {
          id: 'setup-teacher',
          text: "Then choose I'm a Teacher. If your school gave you a staff code, type it in. Then name your first class, and Kidversity gives it a join code to share with your pupils.",
          visual: clip('onboarding_teacher', 'start-role'),
        },
      ],
    },
    {
      title: 'Your class',
      promise: 'Set work, track goals, and keep families informed',
      role: 'teacher',
      beats: [
        teacherBeats[0],
        {
          id: 'teacher-progress',
          text: "Progress shows how the class is moving through their Kidversity lessons: who's rising, who's gone quiet, and the words the class keeps missing, so you know what to reteach.",
          visual: clip('teacher_progress', 'teacher-progress'),
        },
        ...teacherBeats.slice(1),
      ],
    },
    {
      title: 'Get started',
      promise: 'kidversity.app',
      role: 'teacher',
      beats: [
        {
          id: 'teacher-close',
          text: 'Start by sharing your class code, set a target for each pupil, and let Kidversity keep track. Visit kidversity dot app to begin.',
          visual: { kind: 'outro', step: 2 },
        },
      ],
    },
  ],
};

export const parent: Video = {
  id: 'parent',
  title: 'Kidversity for parents',
  role: 'parent',
  chapters: [
    {
      title: 'Getting started',
      promise: 'Link your child in a minute',
      role: 'parent',
      beats: [
        {
          id: 'hello',
          text: "This guide shows parents how to follow their child's learning on Kidversity, and how to hear from school.",
          visual: { kind: 'roles', highlight: ['parent'] },
        },
        browser,
        account,
        {
          id: 'setup-parent',
          text: "Then choose I'm a Parent. Kidversity gives you a family code. Your child types it in on their Me page, and they appear on your Family page straight away.",
          visual: clip('onboarding_parent', 'start-role'),
        },
      ],
    },
    { title: 'Your family', promise: 'Follow your child and hear from school', role: 'parent', beats: parentBeats },
    {
      title: 'Get started',
      promise: 'kidversity.app',
      role: 'parent',
      beats: [
        {
          id: 'parent-close',
          text: 'Check your Family page whenever you like. Kidversity keeps you in the loop. Visit kidversity dot app to begin.',
          visual: { kind: 'outro', step: 2 },
        },
      ],
    },
  ],
};

// --- ACE ------------------------------------------------------------------------

export const ace: Video = {
  id: 'ace',
  title: 'ACE: getting started',
  role: 'ace',
  chapters: [
    {
      title: 'Welcome',
      promise: 'Cambridge AS and A Level, one topic at a time',
      role: 'ace',
      beats: [
        { id: 'ace-welcome', text: 'Welcome to ACE. Advance, conquer, excel.', visual: { kind: 'aceIntro' } },
        {
          id: 'ace-what',
          text: 'ACE is where students prepare for Cambridge AS and A Level Mathematics and Physics. You study one topic at a time, write out your working the way you would in the exam, and get your final answer checked in seconds.',
          visual: clip('ace_landing', 'ace-what'),
        },
      ],
    },
    {
      title: 'Getting started',
      promise: 'Create an account, then join your school',
      role: 'ace',
      beats: [
        {
          id: 'ace-account',
          text: 'To start, go to kidversity dot app slash ace, and create an account with your name, email and a password.',
          visual: clip('ace_create', 'ace-account'),
        },
        {
          id: 'ace-join',
          text: 'Then enter the school code from your teacher. Your subjects appear as soon as you join.',
          visual: clip('ace_join', 'ace-join'),
        },
      ],
    },
    {
      title: 'For students',
      promise: 'Learn, practise, and see your marks',
      role: 'ace',
      beats: [
        {
          id: 'ace-home',
          text: "Your home shows your streak, the questions you've tried and got right, and work waiting for your teacher. Continue picks up exactly where you left off.",
          visual: clip('ace_home', 'ace-home'),
        },
        {
          id: 'ace-channel',
          text: 'Each subject has its own channel, at AS or A2. Inside is your learning path: lessons in syllabus order, each with its progress.',
          visual: clip('ace_home', 'ace-channel'),
        },
        {
          id: 'ace-lesson',
          text: "A lesson starts with what you'll be able to do, a short explanation, and a worked example, step by step.",
          visual: clip('ace_lesson', 'ace-lesson'),
        },
        {
          id: 'ace-practice',
          text: 'Then practise. Write your working one step per line, enter your final answer, and submit. ACE checks the final answer straight away, and shows the worked solution.',
          visual: clip('ace_lesson', 'ace-practice'),
        },
        {
          id: 'ace-feedback',
          text: 'Your working goes to your teacher, who awards the method marks. Their marks and comments appear right under the question.',
          visual: clip('ace_lesson', 'ace-feedback'),
        },
      ],
    },
    {
      title: 'For teachers',
      promise: 'Mark the method, follow every student',
      role: 'aceStaff',
      beats: [
        {
          id: 'ace-staff',
          text: "Teachers and school admins have their own area. The overview shows what's waiting to be marked, who was active this week, how each subject is going, and which students may need support.",
          visual: clip('ace_staff', 'ace-staff'),
        },
        {
          id: 'ace-marking',
          text: "In Marking, open a student's answer to see their working, the approved answer and the marking guide. Award a mark for each step, add a comment, and save. The student sees it in their lesson.",
          visual: clip('ace_marking', 'ace-marking'),
        },
        {
          id: 'ace-progress',
          text: 'Progress shows the whole class at a glance: every lesson, every student, how many questions they tried and got right. Open a student to see their subjects and recent work.',
          visual: clip('ace_progress', 'ace-progress'),
        },
        {
          id: 'ace-people',
          text: "School admins manage people. Share the join code with your students. Teachers join with the same code, and you change their role to Teacher here.",
          visual: clip('ace_people', 'ace-people'),
        },
        {
          id: 'ace-content',
          text: "And Content shows your school's subjects, exactly as students see them.",
          visual: clip('ace_content', 'ace-content'),
        },
      ],
    },
    {
      title: 'Get started',
      promise: 'kidversity.app/ace',
      role: 'ace',
      beats: [
        {
          id: 'ace-close',
          text: "That's ACE. Visit kidversity dot app slash ace, create your account, and enter your school code to begin.",
          visual: { kind: 'aceOutro' },
        },
      ],
    },
  ],
};

export const videos: Video[] = [main, student, teacher, parent, ace];

/** Labels shown beside the part of the screen the camera moves to. */
export const callouts: Record<string, string> = {
  'landing:signup': 'Create account',
  'onboarding:roles': 'Choose who you are',
  'onboarding:codes': 'Class code · Family code',
  'onboarding_teacher:class': 'Staff code · Class name',
  'onboarding_parent:family': 'Your family code',
  'ace_landing:hero': 'AS and A Level, Maths and Physics',
  'ace_create:form': 'Name, email, password',
  'ace_join:code': 'School code from your teacher',
  'ace_join:channels': 'Your subjects',
  'ace_home:stats': 'Streak and answers',
  'ace_home:continue': 'Pick up where you left off',
  'ace_home:path': 'Your learning path',
  'ace_lesson:objectives': 'By the end you can',
  'ace_lesson:review': "Your teacher's marks",
  'ace_staff:kpis': 'What needs you this week',
  'ace_staff:support': 'Students who may need support',
  'ace_marking:guide': 'Marks for each step',
  'ace_progress:grid': 'Every student, every lesson',
  'ace_people:code': 'Join code',
  'ace_people:roles': 'Change role',
  'ace_content:subjects': "As students see them",
  'student_home:next': 'Your next step',
  'student_home:stats': 'Level, XP and streak',
  'student_home:today': 'Work from your teacher',
  'student_lesson:word': 'Listen, then say it',
  'student_labs:benches': 'Experiments you can run',
  'student_maths:levels': 'Twenty levels',
  'rope_hub:ladder': "This week's strongest pullers",
  'student_me:family': 'Link a parent',
  'student_goals:subjects': 'Target vs latest score',
  'teacher_home:code': 'Class join code',
  'teacher_home:attention': 'Who needs you, and why',
  'teacher_progress:hotspots': 'Words the class keeps missing',
  'teacher_assign:dialog': 'Lesson or maths level',
  'teacher_live:question': 'Write your own question',
  'teacher_results:table': 'Latest score / target',
  'teacher_results:maths': 'Baseline, growth, gap to target',
  'teacher_support:share': 'Shared with the family',
  'teacher_support:saved': 'Support plan saved',
  'teacher_upload:template': 'Template for your class',
  'teacher_upload:review': 'Every row checked',
  'teacher_messages:compose': 'Whole class or one family',
  'teacher_messages:receipts': 'Viewed · Acknowledged',
  'parent_family:glance': 'Your child at a glance',
  'parent_family:where': 'Where they are in each subject',
  'parent_goals:subjects': "The teacher's targets",
  'parent_messages:ack': 'Let the teacher know',
  'parent_messages:thread': 'Private to the teacher',
};

/** Camera focuses to ignore (the recorded box missed its target). */
export const skipFocus = new Set<string>(['parent_family:where', 'parent_goals:subjects']);

/** Address shown in the browser bar for each recording. */
export const clipUrls: Record<string, string> = {
  landing: 'kidversity.app',
  onboarding: 'kidversity.app/onboarding',
  onboarding_teacher: 'kidversity.app/onboarding',
  onboarding_parent: 'kidversity.app/onboarding',
  ace_landing: 'kidversity.app/ace',
  ace_create: 'kidversity.app/ace/sign-in',
  ace_join: 'kidversity.app/ace',
  ace_home: 'kidversity.app/ace',
  ace_lesson: 'kidversity.app/ace/l/math-as-derivatives',
  ace_staff: 'kidversity.app/ace/staff',
  ace_marking: 'kidversity.app/ace/staff/marking',
  ace_progress: 'kidversity.app/ace/staff/progress',
  ace_people: 'kidversity.app/ace/staff/people',
  ace_content: 'kidversity.app/ace/staff/content',
  student_home: 'kidversity.app/student/path',
  student_lesson: 'kidversity.app/student/mandarin',
  student_labs: 'kidversity.app/student/practice',
  student_maths: 'kidversity.app/student/practice',
  rope_hub: 'kidversity.app/student/play',
  rope_arena: 'kidversity.app/student/rope',
  student_me: 'kidversity.app/student/profile',
  student_goals: 'kidversity.app/student/path',
  teacher_home: 'kidversity.app/teacher/home',
  teacher_progress: 'kidversity.app/teacher/progress',
  teacher_assign: 'kidversity.app/teacher/assign',
  teacher_live: 'kidversity.app/teacher/live',
  teacher_results: 'kidversity.app/teacher/results',
  teacher_support: 'kidversity.app/teacher/pupil',
  teacher_upload: 'kidversity.app/teacher/results/upload',
  teacher_messages: 'kidversity.app/teacher/messages',
  parent_family: 'kidversity.app/parent/family',
  parent_goals: 'kidversity.app/parent/family',
  parent_messages: 'kidversity.app/parent/messages',
};
