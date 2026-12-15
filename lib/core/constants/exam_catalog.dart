/// Fixed taxonomy for SSC / RRB mock tests and previous-year papers.
///
/// Mock tests:  category → subject → test type (Topic wise / Full Test).
/// Free course: category → PYP questions → exam-wise folder.
class ExamCatalog {
  ExamCatalog._();

  static const subjects = ['Maths', 'Reasoning'];

  static const topicWise = 'Topic wise';
  static const fullTest = 'Full Test';
  static const pyp = 'PYP';

  /// Test types that belong under a subject (everything except PYP).
  static const subjectTestTypes = [topicWise, fullTest];

  static const _exams = {
    'ssc': ['CGL', 'CHSL', 'MTS', 'GD', 'CPO', 'Stenographer'],
    'rrb': ['NTPC', 'Group D', 'ALP', 'JE'],
  };

  /// Exam folders for previous-year papers in [category].
  static List<String> examsFor(String category) => _exams[category] ?? const [];

  /// True for categories that use the subject / PYP structure.
  static bool usesCatalog(String category) => _exams.containsKey(category);
}
