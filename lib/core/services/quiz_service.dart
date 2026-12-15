import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rrb_course_app/core/models/quiz_model.dart';

class QuizService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Get all quizzes
  Stream<List<QuizModel>> streamQuizzes() {
    return _firestore
        .collection('quizzes')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => QuizModel.fromMap(doc.id, doc.data()))
            .toList());
  }

  // Get quiz by ID
  Future<QuizModel?> getQuiz(String quizId) async {
    final doc = await _firestore.collection('quizzes').doc(quizId).get();
    if (!doc.exists || doc.data() == null) return null;
    return QuizModel.fromMap(doc.id, doc.data()!);
  }

  // Get questions for a quiz
  Stream<List<QuestionModel>> streamQuestions(String quizId) {
    return _firestore
        .collection('quizzes')
        .doc(quizId)
        .collection('questions')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => QuestionModel.fromMap(doc.id, doc.data()))
            .toList());
  }

  // Get questions (one-time fetch for taking quiz)
  Future<List<QuestionModel>> getQuestions(String quizId) async {
    final snapshot = await _firestore
        .collection('quizzes')
        .doc(quizId)
        .collection('questions')
        .get();
    return snapshot.docs
        .map((doc) => QuestionModel.fromMap(doc.id, doc.data()))
        .toList();
  }

  // Create quiz manually with questions
  Future<QuizModel> createQuiz({
    required String title,
    required String description,
    required int duration,
    required List<QuestionModel> questions,
  }) async {
    final quizRef = _firestore.collection('quizzes').doc();
    final quiz = QuizModel(
      id: quizRef.id,
      title: title,
      description: description,
      duration: duration,
      totalQuestions: questions.length,
      createdAt: DateTime.now(),
    );

    await quizRef.set(quiz.toMap());

    // Add questions to subcollection
    final questionsRef = quizRef.collection('questions');
    for (int i = 0; i < questions.length; i++) {
      await questionsRef.add(questions[i].toMap());
    }

    return quiz;
  }

  // Create a PDF quiz: questions live in the uploaded PDF, scored against an
  // answer key. Stored as a single document (answer key inline).
  Future<QuizModel> createPdfQuiz({
    required String title,
    required String description,
    required int duration,
    required String category,
    String subCategory = '',
    String subject = '',
    String testType = '',
    String exam = '',
    String language = 'en',
    required List<QuestionModel> questions,
    bool isPaid = false,
    double price = 0,
  }) async {
    final quizRef = _firestore.collection('quizzes').doc();
    final quiz = QuizModel(
      id: quizRef.id,
      title: title,
      description: description,
      duration: duration,
      totalQuestions: questions.length,
      createdAt: DateTime.now(),
      category: category,
      subCategory: subCategory,
      subject: subject,
      testType: testType,
      exam: exam,
      language: language,
      questions: questions,
      isPaid: isPaid,
      price: isPaid ? price : 0,
    );
    await quizRef.set(quiz.toMap());
    return quiz;
  }

  // Switch a quiz between free and paid (price must be a billing tier), and
  // optionally change its language ('en' | 'ta').
  Future<void> updateQuizPricing(String quizId,
      {required bool isPaid, double price = 0, String? language}) async {
    await _firestore.collection('quizzes').doc(quizId).update({
      'isPaid': isPaid,
      'price': isPaid ? price : 0,
      if (language != null) 'language': language,
    });
  }

  // Save quiz result (with marks)
  Future<void> saveQuizResult({
    required String quizId,
    required String quizTitle,
    required String userId,
    required int totalQuestions,
    required int correctAnswers,
    required int obtainedMarks,
    required int totalMarks,
  }) async {
    final percentage =
        totalQuestions == 0 ? 0.0 : (correctAnswers / totalQuestions) * 100;

    await _firestore.collection('quizResults').add({
      'quizId': quizId,
      'quizTitle': quizTitle,
      'userId': userId,
      'totalQuestions': totalQuestions,
      'correctAnswers': correctAnswers,
      'obtainedMarks': obtainedMarks,
      'totalMarks': totalMarks,
      'percentage': percentage,
      'attemptedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  // Get user's quiz results (newest first; sorted client-side to avoid
  // needing a composite Firestore index).
  Stream<List<QuizResultModel>> streamUserResults(String userId) {
    return _firestore
        .collection('quizResults')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      final results = snapshot.docs
          .map((doc) => QuizResultModel.fromMap(doc.id, doc.data()))
          .toList()
        ..sort((a, b) => b.attemptedAt.compareTo(a.attemptedAt));
      return results;
    });
  }

  // Delete quiz
  Future<void> deleteQuiz(String quizId) async {
    final quizRef = _firestore.collection('quizzes').doc(quizId);
    // Delete the quiz itself first: PDF/imported mock tests keep their
    // questions inline, so this is all most quizzes need.
    await quizRef.delete();
    // Best-effort cleanup of the legacy `questions` subcollection (manual
    // quizzes). A failure here must not block the delete above.
    try {
      final questions = await quizRef.collection('questions').get();
      final batch = _firestore.batch();
      for (final doc in questions.docs) {
        batch.delete(doc.reference);
      }
      if (questions.docs.isNotEmpty) await batch.commit();
    } catch (_) {}
  }
}
