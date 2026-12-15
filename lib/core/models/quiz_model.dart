import 'package:cloud_firestore/cloud_firestore.dart';

/// One entry in a PDF quiz's answer key: the correct option (and marks) for a
/// given question number. The question text itself lives in the uploaded PDF.
class AnswerEntry {
  final int number; // 1-based question number
  final String answer; // 'A' | 'B' | 'C' | 'D'
  final int marks;

  const AnswerEntry({
    required this.number,
    required this.answer,
    this.marks = 1,
  });

  Map<String, dynamic> toMap() =>
      {'number': number, 'answer': answer, 'marks': marks};

  factory AnswerEntry.fromMap(Map<String, dynamic> map) => AnswerEntry(
        number: map['number'] as int? ?? 0,
        answer: (map['answer'] as String? ?? 'A').toUpperCase(),
        marks: map['marks'] as int? ?? 1,
      );
}

/// Test languages offered to admins (upload) and students (filter).
const Map<String, String> kQuizLanguages = {
  'en': 'English',
  'ta': 'தமிழ் (Tamil)',
};

class QuizModel {
  final String id;
  final String title;
  final String description;
  final int duration; // in minutes
  final int totalQuestions;
  final DateTime createdAt;
  final String? pdfUrl;

  /// Exam category this quiz belongs to: 'ssc' | 'rrb' | 'general_science'.
  final String category;

  /// Sub-category within General Science (e.g. test type / subject). Empty for
  /// RRB / SSC.
  final String subCategory;

  /// SSC / RRB only: 'Maths' | 'Reasoning' for subject tests, empty for PYP.
  final String subject;

  /// SSC / RRB only: 'Topic wise' | 'Full Test' | 'PYP' (see ExamCatalog).
  final String testType;

  /// SSC / RRB previous-year papers: the exam folder (e.g. 'NTPC', 'CGL').
  final String exam;

  /// Language of the test: 'en' (English) | 'ta' (Tamil). Tests saved before
  /// this field existed are treated as English.
  final String language;

  /// Legacy answer key (older PDF+answer-key quizzes).
  final List<AnswerEntry> answerKey;

  /// Full questions (text + options + correct answer) shown in-app.
  final List<QuestionModel> questions;

  /// Paid tests must be bought (Play Billing) before they can be taken;
  /// [price] is the whole-rupee amount of a `course_tier_<amount>` Play product.
  final bool isPaid;
  final double price;

  const QuizModel({
    required this.id,
    required this.title,
    required this.description,
    required this.duration,
    required this.totalQuestions,
    required this.createdAt,
    this.pdfUrl,
    this.category = '',
    this.subCategory = '',
    this.subject = '',
    this.testType = '',
    this.exam = '',
    this.language = 'en',
    this.answerKey = const [],
    this.questions = const [],
    this.isPaid = false,
    this.price = 0,
  });

  /// Total marks across the whole quiz.
  int get totalMarks => questions.isNotEmpty
      ? questions.fold(0, (acc, q) => acc + q.marks)
      : answerKey.fold(0, (acc, e) => acc + e.marks);

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'duration': duration,
      'totalQuestions': totalQuestions,
      'createdAt': Timestamp.fromDate(createdAt),
      'pdfUrl': pdfUrl,
      'category': category,
      'subCategory': subCategory,
      'subject': subject,
      'testType': testType,
      'exam': exam,
      'language': language,
      'answerKey': answerKey.map((e) => e.toMap()).toList(),
      'questions': questions.map((q) => q.toMap()).toList(),
      'isPaid': isPaid,
      'price': price,
    };
  }

  factory QuizModel.fromMap(String id, Map<String, dynamic> map) {
    final rawKey = (map['answerKey'] as List?) ?? const [];
    return QuizModel(
      id: id,
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      duration: map['duration'] as int? ?? 30,
      totalQuestions: map['totalQuestions'] as int? ?? 0,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      pdfUrl: map['pdfUrl'] as String?,
      category: map['category'] as String? ?? '',
      subCategory: map['subCategory'] as String? ?? '',
      subject: map['subject'] as String? ?? '',
      testType: map['testType'] as String? ?? '',
      exam: map['exam'] as String? ?? '',
      language: kQuizLanguages.containsKey(map['language'])
          ? map['language'] as String
          : 'en',
      answerKey: rawKey
          .map((e) => AnswerEntry.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList()
        ..sort((a, b) => a.number.compareTo(b.number)),
      questions: ((map['questions'] as List?) ?? const [])
          .asMap()
          .entries
          .map((e) => QuestionModel.fromMap(
              '${e.key}', Map<String, dynamic>.from(e.value as Map)))
          .toList(),
      isPaid: map['isPaid'] as bool? ?? false,
      price: (map['price'] as num?)?.toDouble() ?? 0,
    );
  }

  QuizModel copyWith({
    String? id,
    String? title,
    String? description,
    int? duration,
    int? totalQuestions,
    DateTime? createdAt,
    String? pdfUrl,
    String? category,
    String? subCategory,
    String? subject,
    String? testType,
    String? exam,
    String? language,
    List<AnswerEntry>? answerKey,
    List<QuestionModel>? questions,
    bool? isPaid,
    double? price,
  }) {
    return QuizModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      duration: duration ?? this.duration,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      createdAt: createdAt ?? this.createdAt,
      pdfUrl: pdfUrl ?? this.pdfUrl,
      category: category ?? this.category,
      subCategory: subCategory ?? this.subCategory,
      subject: subject ?? this.subject,
      testType: testType ?? this.testType,
      exam: exam ?? this.exam,
      language: language ?? this.language,
      answerKey: answerKey ?? this.answerKey,
      questions: questions ?? this.questions,
      isPaid: isPaid ?? this.isPaid,
      price: price ?? this.price,
    );
  }
}

class QuestionModel {
  final String id;
  final String questionText;
  final String optionA;
  final String optionB;
  final String optionC;
  final String optionD;
  final String correctAnswer; // A, B, C, or D
  final int marks;

  const QuestionModel({
    required this.id,
    required this.questionText,
    required this.optionA,
    required this.optionB,
    required this.optionC,
    required this.optionD,
    required this.correctAnswer,
    this.marks = 1,
  });

  Map<String, dynamic> toMap() {
    return {
      'questionText': questionText,
      'optionA': optionA,
      'optionB': optionB,
      'optionC': optionC,
      'optionD': optionD,
      'correctAnswer': correctAnswer,
      'marks': marks,
    };
  }

  factory QuestionModel.fromMap(String id, Map<String, dynamic> map) {
    return QuestionModel(
      id: id,
      questionText: map['questionText'] as String? ?? '',
      optionA: map['optionA'] as String? ?? '',
      optionB: map['optionB'] as String? ?? '',
      optionC: map['optionC'] as String? ?? '',
      optionD: map['optionD'] as String? ?? '',
      correctAnswer: map['correctAnswer'] as String? ?? 'A',
      marks: map['marks'] as int? ?? 1,
    );
  }
}

class QuizResultModel {
  final String id;
  final String quizId;
  final String quizTitle;
  final String userId;
  final int totalQuestions;
  final int correctAnswers;
  final int obtainedMarks;
  final int totalMarks;
  final double percentage;
  final DateTime attemptedAt;

  const QuizResultModel({
    required this.id,
    required this.quizId,
    required this.userId,
    required this.totalQuestions,
    required this.correctAnswers,
    required this.obtainedMarks,
    required this.totalMarks,
    required this.percentage,
    required this.attemptedAt,
    this.quizTitle = '',
  });

  Map<String, dynamic> toMap() {
    return {
      'quizId': quizId,
      'userId': userId,
      'totalQuestions': totalQuestions,
      'correctAnswers': correctAnswers,
      'obtainedMarks': obtainedMarks,
      'totalMarks': totalMarks,
      'percentage': percentage,
      'attemptedAt': Timestamp.fromDate(attemptedAt),
    };
  }

  factory QuizResultModel.fromMap(String id, Map<String, dynamic> map) {
    return QuizResultModel(
      id: id,
      quizId: map['quizId'] as String? ?? '',
      quizTitle: map['quizTitle'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      totalQuestions: map['totalQuestions'] as int? ?? 0,
      correctAnswers: map['correctAnswers'] as int? ?? 0,
      obtainedMarks: map['obtainedMarks'] as int? ?? 0,
      totalMarks: map['totalMarks'] as int? ?? 0,
      percentage: (map['percentage'] as num?)?.toDouble() ?? 0,
      attemptedAt: (map['attemptedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
