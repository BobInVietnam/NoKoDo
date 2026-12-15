import 'package:flutter/widgets.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/models/lesson_question.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/utils/trial_logger.dart';

typedef QuestionAnswerState = ({int status, List<String> draft});

class WeekPracticeLessonViewModel extends ChangeNotifier {
  WeekPracticeLessonViewModel(this._repoManager, this._unitId);

  final RepoManager _repoManager;
  final String _unitId;
  bool _resultSubmitted = false;
  bool _exitResultSubmitted = false;
  Future<void>? _pendingResultUpload;

  TrialLogger get _trialLogger => _repoManager.trialLogger;
  final PageController pageController = PageController(keepPage: false);

  static const int undone = 0;
  static const int correct = 1;
  static const int incorrect = 2;

  List<Lesson> _lessonList = [];
  List<Lesson> get lessonList => _lessonList;

  int _currentLessonIndex = -1;
  int _currentQuestionIndex = 0;
  List<LessonQuestion> _lessonQuestionList = [];
  List<List<int>> _choiceOrders = [];
  bool _isHintRevealed = false;

  List<int> choiceOrderFor(int questionIndex) => _choiceOrders[questionIndex];

  List<QuestionAnswerState> _answerList = [];
  List<QuestionAnswerState> get answerList => _answerList;

  int get currentLessonIndex => _currentLessonIndex;
  int get currentQuestionIndex => _currentQuestionIndex;
  List<LessonQuestion> get lessonQuestionList => _lessonQuestionList;

  List<String> get _currentHints =>
      _currentQuestionIndex < _lessonQuestionList.length
          ? _lessonQuestionList[_currentQuestionIndex].hint
          : const [];

  bool get hasHint => _currentHints.isNotEmpty;
  List<String> get activeHints => _isHintRevealed ? _currentHints : const [];

  void toggleHint() {
    if (!hasHint) return;
    _isHintRevealed = !_isHintRevealed;
    if (_isHintRevealed) {
      _trialLogger.logEvent(
        eventType: 'HINT_SHOWN',
        eventCode: 'hint',
        payload: {'hint': _currentHints.toString()},
      );
    }
    notifyListeners();
  }

  void setLessons(List<Lesson> lessons) {
    _submitResultIfEligible(onExit: true);
    _lessonList = List.unmodifiable(lessons);
    quitLesson();
  }

  void logLessonOpened(Lesson lesson) {
    _trialLogger.logEvent(
      eventType: 'LESSON_OPENED',
      eventCode: 'lessonopen',
      payload: {
        'lessonId': lesson.id,
        'lessonName': lesson.name,
        'lessonType': lesson.type,
      },
    );
  }

  void selectLesson(int index) {
    if (pageController.hasClients) pageController.jumpToPage(0);
    _currentLessonIndex = index;
    _resultSubmitted = false;
    _exitResultSubmitted = false;
    _currentQuestionIndex = 0;
    _isHintRevealed = false;

    final lessonContent = _lessonList[index].content['questions'] as List;

    _lessonQuestionList = lessonContent
        .map((item) => LessonQuestion.fromMap(Map<String, dynamic>.from(item)))
        .toList();
    _choiceOrders = [
      for (final question in _lessonQuestionList)
        if (question.type == 1)
          List<int>.unmodifiable(
            List<int>.generate(question.choices?.length ?? 0, (index) => index)
              ..shuffle(),
          )
        else
          const <int>[],
    ];
    _answerList = List.filled(
      _lessonQuestionList.length,
      (status: undone, draft: const <String>[]),
    );

    if (_lessonQuestionList.isNotEmpty) {
      _logQuestionShown(0);
    }
    notifyListeners();
  }

  void quitLesson() {
    _submitResultIfEligible(onExit: true);
    _currentLessonIndex = -1;
    _currentQuestionIndex = 0;
    _isHintRevealed = false;
    _lessonQuestionList = List.empty();
    _choiceOrders = [];
    _answerList = List.empty();
    notifyListeners();
  }

  void submitAnswer(List<String> inputs) {
    if (_currentLessonIndex < 0 ||
        _currentQuestionIndex >= _lessonQuestionList.length) {
      return;
    }
    if (_answerList[_currentQuestionIndex].status == correct) return;

    final question = _lessonQuestionList[_currentQuestionIndex];
    _recordAnswer(
      question,
      inputs,
      isCorrect: question.type == 5 || question.isCorrectAnswer(inputs),
    );
    _submitResultIfEligible();
    notifyListeners();
  }

  void _submitResultIfEligible({bool onExit = false}) {
    if (_currentLessonIndex < 0 ||
        (onExit ? _exitResultSubmitted : _resultSubmitted)) {
      return;
    }
    final total = _answerList.length;
    final completed = correctCount;
    if (total == 0 || completed * 5 < total * 4) return;

    if (onExit) {
      _exitResultSubmitted = true;
    } else {
      _resultSubmitted = true;
    }
    _pendingResultUpload = _uploadResult(
      _pendingResultUpload,
      _lessonList[_currentLessonIndex].id,
      completed,
      total,
    );
  }

  Future<void> _uploadResult(
    Future<void>? previous,
    String lessonId,
    int completed,
    int total,
  ) async {
    if (previous != null) await previous;
    try {
      await _repoManager.sendLessonResult(lessonId, {
        'completed': true,
        'completedQuestions': completed,
        'totalQuestions': total,
      }, unitId: _unitId);
    } catch (error) {
      debugPrint('Week Practice lesson result sync failed: $error');
    }
  }

  void saveAnswerDraft(int index, List<String> draft) {
    if (index != _currentQuestionIndex || index >= _answerList.length) return;
    final status = _answerList[index].status;
    if (status == correct) return;
    _answerList[index] = (status: status, draft: List.unmodifiable(draft));
  }

  void _recordAnswer(
    LessonQuestion question,
    List<String> inputs, {
    required bool isCorrect,
  }) {
    _answerList[_currentQuestionIndex] = (
      status: isCorrect ? correct : incorrect,
      draft: _answerList[_currentQuestionIndex].draft,
    );

    _trialLogger.logEvent(
      eventType: isCorrect ? 'CORRECT' : 'INCORRECT',
      eventCode: isCorrect ? 'correct' : 'incorrect',
      payload: {'questionId': question.id, 'response': inputs},
    );
  }

  void goToQuestion(int index) {
    if (!pageController.hasClients ||
        index < 0 ||
        index >= _lessonQuestionList.length) {
      return;
    }
    _trialLogger.logEvent(
      eventType: "QUESTION_SWITCH",
      eventCode: "qchange",
      payload: {"from": currentQuestionIndex, "to": index},
    );
    pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  void onQuestionPageChanged(int index) {
    if (index == _currentQuestionIndex ||
        index < 0 ||
        index >= _lessonQuestionList.length) {
      return;
    }
    _currentQuestionIndex = index;
    _isHintRevealed = false;
    _logQuestionShown(index);
    notifyListeners();
  }

  void _logQuestionShown(int index) {
    final question = _lessonQuestionList[index];
    final choices = question.choices;
    _trialLogger.logEvent(
      eventType: "STIMULUS_SHOWN",
      eventCode: "shown",
      payload: {
        "questionId": question.id,
        "type": question.type,
        "question": question.question,
        "choices": question.type == 1 && choices != null
            ? [
                for (final choiceIndex in choiceOrderFor(index))
                  choices[choiceIndex],
              ]
            : choices,
        "correctAnswer": question.answer,
      },
    );
  }

  int get correctCount =>
      _answerList.where((answer) => answer.status == correct).length;
  bool get isLessonCompleted =>
      _answerList.isNotEmpty && correctCount == _answerList.length;

  @override
  void dispose() {
    _submitResultIfEligible(onExit: true);
    pageController.dispose();
    super.dispose();
  }
}
