import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/dictionary_entry.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/models/lesson_question.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/utils/audio_recorder.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:path/path.dart';

enum TtsMode { none, paragraph, all, selection }

typedef QuestionAnswerState = ({int status, List<String> draft});

class WeekPracticeViewModel extends ChangeNotifier {
  final RepoManager repoManager;
  final String unitId;
  final TtsService _ttsService;
  final LocalDatabase _localDatabase;
  final AudioRecorder audioRecorder;

  final ScrollController scrollController = ScrollController();

  final PageController pageController = PageController(keepPage: false);

  // Per-question status
  static const int undone = 0;
  static const int correct = 1;
  static const int incorrect = 2;

  String _unitName = "";
  String _displayContent = "";
  String _content = "abc";
  String _shortContent = "a";
  String _author = "a";
  List<Lesson> _lessonList = [];
  bool _isLoading = true;

  String get unitName => _unitName;
  String get displayContent => _displayContent;
  String get author => _author;
  List<Lesson> get lessonList => _lessonList;
  TtsMode _currentTtsMode = TtsMode.none;
  TtsMode get activeTtsMode =>
      ttsState == TtsState.playing ? _currentTtsMode : TtsMode.none;

  //Reading stuffs
  int _currentWordStart = -1;
  int _currentWordEnd = -1;
  int _currentOffset = 0;
  bool _isReadingContent = false;
  List<String> _paragraphs = List.empty();
  int _selectedParagraphIndex = 0;
  bool _isSimplified = false;
  bool _areParagraphsMerged = false;
  String? _currentSelection;
  bool _isReadingHidden = false;

  String? get currentSelection => _currentSelection;
  int get currentWordStart => _currentWordStart;
  int get currentWordEnd => _currentWordEnd;
  List<String> get paragraphs => _paragraphs;
  int get selectedParagraphIndex => _selectedParagraphIndex;
  bool get isSimplified => _isSimplified;
  bool get areParagraphsMerged => _areParagraphsMerged;
  bool get isReadingHidden => _isReadingHidden;
  TtsState get ttsState => _ttsService.ttsState;

  //Lesson stuffs
  int _currentLessonIndex = -1;
  int _currentQuestionIndex = 0;
  List<LessonQuestion> _lessonQuestionList = [];


  List<QuestionAnswerState> _answerList = [];
  List<QuestionAnswerState> get answerList => _answerList;

  int? get currentLessonIndex => _currentLessonIndex;
  int get currentQuestionIndex => _currentQuestionIndex;
  List<LessonQuestion> get lessonQuestionList => _lessonQuestionList;

  //Indicator
  bool _hasReadParagraph = false;
  bool _hasReadAll = false;
  bool _scrolledToBottom = false;
  bool _isUploadingAudio = false;
  bool _isDisposed = false;
  bool _isMessageUpdated = false;
  String _audioMessage = "Đã lưu audio trên CSDL";

  bool get isLoading => _isLoading;
  bool get scrolledToBottom => _scrolledToBottom;
  bool get hasReadParagraph => _hasReadParagraph;
  bool get hasReadAll => _hasReadAll;
  bool get isUploadingAudio => _isUploadingAudio;
  bool get isMessageUpdated => _isMessageUpdated;
  String get audioMessage => _audioMessage;

  Future<void> _fetchUnitContents(Map<String, dynamic>? customSettings) async {
    _isLoading = true;
    notifyListeners();

    try {
      Map<String, dynamic> jsonContent = await repoManager.getUnitDetail(unitId);
      _unitName = jsonContent["name"] as String;
      _content = jsonContent["readingContent"] as String;
      _shortContent = jsonContent["shortenedReadingContent"] as String;
      _author = jsonContent["author"] as String;
      _lessonList = (jsonContent["lessons"] as List).map((map) => Lesson.fromMap(map)).toList();

      repoManager.trialLogger.startTrial(
        trialType: 'READING',
        trialCode: 'r',
        trialName: unitName,
      );
      repoManager.trialLogger.logEvent(
        eventType: 'STIMULUS_SHOWN',
        eventCode: 'shown',
        payload: {
          'content': _content,
          'initialSettings': customSettings ?? repoManager.currentStudent?.settings ?? {},
        },
      );
    } catch (e) {
      debugPrint("Error fetching lessons: $e");
    } finally {
      _displayContent = _content;
      _extractParagraphs(_displayContent);
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _initializeTts() async {
    try {
      _ttsService.addListener(_onTtsChanged);
      _ttsService.onWordProgress = (text, start, end, word) {
        if (_isReadingContent) {
          _currentWordStart = start + _currentOffset;
          _currentWordEnd = end + _currentOffset;
          debugPrint(text.substring(start, end));
          notifyListeners();
        }
      };
    } catch (e) {
      debugPrint("TTS Initialization failed: $e");
    }
  }

  void _onScroll() {
    if (scrollController.hasClients) {
      final maxScroll = scrollController.position.maxScrollExtent;
      final currentScroll = scrollController.position.pixels;
      // Triggers scrolled to bottom when within a 15-pixel tolerance
      if (currentScroll >= maxScroll - 15) {
        _hasReadParagraph = true;
      }
    }
  }


  WeekPracticeViewModel({
    required this.repoManager,
    required this.unitId,
    required this._ttsService,
    required this._localDatabase,
    required this.audioRecorder,
    Map<String, dynamic>? customSettings,
  }) {
    scrollController.addListener(_onScroll);
    _fetchUnitContents(customSettings);
    _initializeTts();
  }

  void _onTtsChanged() {
    notifyListeners();
  }

  void _extractParagraphs(String text) {
    _paragraphs =
        text.split('\n\n')
            .map((p) => p.trim())
            .where((p) => p.isNotEmpty)
            .toList();
  }

  // ===== TTS =====

  void toggleTtsParagraph() {
    if (ttsState == TtsState.playing && _currentTtsMode == TtsMode.paragraph) {
      _ttsService.stop();
      handleStopReading();
    } else {
      if (ttsState == TtsState.playing) {
        _ttsService.stop();
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_STOP',
          eventCode: 'ttsstop',
          payload: {},
        );
      }
      _currentTtsMode = TtsMode.paragraph;
      _hasReadParagraph = true;
      _currentOffset = 0;
      _currentWordStart = -1;
      _currentWordEnd = -1;
      if (_paragraphs.isNotEmpty &&
          _selectedParagraphIndex < _paragraphs.length) {
        final textToRead = _paragraphs[_selectedParagraphIndex];
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_START',
          eventCode: 'ttsstart',
          payload: {'content': textToRead},
        );
        _isReadingContent = true;
        _ttsService.speak(
          textToRead,
          onComplete: () {
            handleStopReading();
          },
        );
      }
      notifyListeners();
    }
  }

  void toggleTtsSelection() {
    if (ttsState == TtsState.playing && _currentTtsMode == TtsMode.selection) {
      _ttsService.stop();
      handleStopReading();
    } else {
      if (ttsState == TtsState.playing) {
        _ttsService.stop();
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_STOP',
          eventCode: 'ttsstop',
          payload: {},
        );
      }
      if (currentSelection != null) {
        _currentTtsMode = TtsMode.selection;
        _currentWordStart = -1;
        _currentWordEnd = -1;
        final textToRead = currentSelection!;
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_START',
          eventCode: 'ttsstart',
          payload: {'content': textToRead},
        );
        _isReadingContent = true;
        _ttsService.speak(
          textToRead,
          onComplete: () {
            handleStopReading();
          },
        );
        notifyListeners();
      }
    }
  }

  void toggleTtsAll() {
    if (ttsState == TtsState.playing && _currentTtsMode == TtsMode.all) {
      _ttsService.stop();
      handleStopReading();
    } else {
      if (ttsState == TtsState.playing) {
        _ttsService.stop();
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_STOP',
          eventCode: 'ttsstop',
          payload: {},
        );
      }
      selectParagraph(0);
      _currentTtsMode = TtsMode.all;
      _hasReadAll = true;
      repoManager.trialLogger.logEvent(
        eventType: 'TTS_START',
        eventCode: 'ttsstart',
        payload: {'content': _displayContent},
      );
      _isReadingContent = true;
      _readParagraphSequentially(_selectedParagraphIndex);
    }
  }

  void _readParagraphSequentially(int index) {
    if (index < _paragraphs.length) {
      _selectedParagraphIndex = index;
      _currentOffset = 0;
      _currentWordStart = -1;
      _currentWordEnd = -1;
      notifyListeners();

      _ttsService.speak(
        _paragraphs[index],
        onComplete: () {
          if (_currentTtsMode == TtsMode.all) {
            _readParagraphSequentially(index + 1);
          } else {
           handleStopReading();
          }
        },
      );
    } else {
      _ttsService.stop();
      handleStopReading();
    }
  }

  void handleStopReading() {
    repoManager.trialLogger.logEvent(
      eventType: 'TTS_STOP',
      eventCode: 'ttsstop',
      payload: {},
    );
    _currentTtsMode = TtsMode.none;
    _currentWordStart = -1;
    _currentWordEnd = -1;
    _isReadingContent = false;
    notifyListeners();
  }

  // ===== Paragraphs =====

  void toggleHideReading() {
    _isReadingHidden = !_isReadingHidden;
    notifyListeners();
  }

  void toggleParagraphLayout() {
    _areParagraphsMerged = !_areParagraphsMerged;
    _refreshParagraphs();
  }

  void toggleSimplify() {
    _isSimplified = !_isSimplified;
    _displayContent = _isSimplified ? _shortContent : _content;
    _refreshParagraphs();
  }

  void _refreshParagraphs() {
    if (ttsState == TtsState.playing &&
        _currentTtsMode != TtsMode.none) {
      _ttsService.stop();
      handleStopReading();
    }
    _selectedParagraphIndex = 0;
    _currentSelection = null;
    _currentOffset = 0;
    if (_areParagraphsMerged && _displayContent.trim().isNotEmpty) {
      _paragraphs = [_displayContent];
    } else {
      _extractParagraphs(_displayContent);
    }
    notifyListeners();
  }

  void selectParagraph(int index) {
    if (index >= 0 && index < _paragraphs.length) {
      final oldIndex = _selectedParagraphIndex;
      _selectedParagraphIndex = index;
      if (oldIndex != index) {
        repoManager.trialLogger.logEvent(
          eventType: 'PARAGRAPH_CHANGE',
          eventCode: 'pgchange',
          payload: {'from': oldIndex, 'to': index},
        );
      }
      notifyListeners();
    }
  }

  TtsService get ttsService => _ttsService;

  bool isSelectionHighlighted(NokodoSettings settings) {
    return settings.highlights.contains(_currentSelection?.trim());
  }

  Future<DictionaryEntry?> getWordDefinition() async {
    final text = _currentSelection?.trim();
    if (text == null || text.isEmpty) return null;

    final entry = await _localDatabase.getDictionaryEntryByWord(
      text.toLowerCase(),
    );
    repoManager.trialLogger.logEvent(
      eventType: 'DICTIONARY_LOOKUP',
      eventCode: 'dictlookup',
      payload: {'content': text, 'success': entry != null},
    );
    return entry;
  }

  Future<void> toggleSelectionHighlight(NokodoSettings settings) async {
    final text = _currentSelection?.trim();
    if (text == null || text.isEmpty) return;

    final wasHighlighted = isSelectionHighlighted(settings);
    if (wasHighlighted) {
      await settings.removeHighlight(_localDatabase, text);
    } else {
      await settings.addHighlight(_localDatabase, text);
    }
    repoManager.trialLogger.logEvent(
      eventType: wasHighlighted ? 'UNHIGHLIGHT_TEXT' : 'HIGHLIGHT_TEXT',
      eventCode: wasHighlighted ? 'unhighlight' : 'highlight',
      payload: {'content': text},
    );
  }

  void updateSelection(String? selection, int offset) {
    if (selection == null) {
      if (ttsState == TtsState.playing) {
        handleStopReading();
      }
      debugPrint("READING: Removed selection");
    }
    _currentSelection = selection;
    _currentOffset = offset;
    debugPrint("READING: Current selection: $currentSelection");
    notifyListeners();
  }

  // ===== Recording =====

  Future<String?> toggleRecording() async {
    if (_isUploadingAudio) return null;
    if (audioRecorder.isRecording) {
      await stopRecorder();
      return audioMessage;
    }
    await startRecorder();
    return null;
  }

  Future<void> startRecorder() async {
    await audioRecorder.record(
      sid: repoManager.currentStudent?.getFormattedSid() ?? "S0",
    );
    repoManager.trialLogger.logEvent(
      eventType: "RECORD_START",
      eventCode: "record",
      payload: {"name": audioRecorder.recordingName},
    );
    notifyListeners();
  }

  Future<void> stopRecorder() async {
    if (_isUploadingAudio) return;
    _isUploadingAudio = true;
    notifyListeners();
    try {
      final audioFile = await audioRecorder.stop();
      repoManager.trialLogger.logEvent(
        eventType: "RECORD_END",
        eventCode: "recordend",
        payload: {},
      );
      if (audioFile == null) throw Exception('Recording failed');
      await repoManager.sendAudioFile(audioFile);
      _audioMessage = "Đã lưu audio trên CSDL";
    } catch (e) {
      _audioMessage = "Lỗi: $e";
    } finally {
      _isUploadingAudio = false;
      _isMessageUpdated = true;
      if (!_isDisposed) notifyListeners();
    }
  }

  // ===== Lesson =====

  void selectLesson(int index) {
    if (pageController.hasClients) pageController.jumpToPage(0);
    _currentLessonIndex = index;
    _currentQuestionIndex = 0;

    final List<dynamic> lessonContent =
    _lessonList[index].content['questions'];

    _lessonQuestionList = lessonContent
        .map((item) => LessonQuestion.fromMap(
      Map<String, dynamic>.from(item),
    ))
        .toList();
    _answerList = List.filled(
      _lessonQuestionList.length,
      (status: undone, draft: const <String>[]),
    );

    notifyListeners();
  }

  void quitLesson() {
    _currentLessonIndex = -1;
    _currentQuestionIndex = 0;
    _lessonQuestionList = List.empty();
    _answerList = List.empty();
    notifyListeners();
  }

  void submitAnswer(List<String> inputs) {
    if (_currentLessonIndex < 0 || _currentQuestionIndex >= _lessonQuestionList.length) return;
    if (_answerList[_currentQuestionIndex].status == correct) return; // already passed

    final question = _lessonQuestionList[_currentQuestionIndex];
    _recordAnswer(
      question,
      inputs,
      isCorrect: question.type == 5 || question.isCorrectAnswer(inputs),
    );
    notifyListeners();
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

    repoManager.trialLogger.logEvent(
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
    repoManager.trialLogger.logEvent(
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
    repoManager.trialLogger.logEvent(
      eventType: "STIMULUS_SHOWN",
      eventCode: "shown",
      payload: {
        "questionId": lessonQuestionList[index].id,
        "type": lessonQuestionList[index].type,
        "question": lessonQuestionList[index].question,
        "choices": lessonQuestionList[index].choices,
        "correctAnswer": lessonQuestionList[index].answer,
      },
    );
    notifyListeners();
  }

  int get correctCount => _answerList.where((answer) => answer.status == correct).length;
  bool get isLessonCompleted =>
      _answerList.isNotEmpty && correctCount == _answerList.length;

  String toggleSnackbarMessage() {
    _isMessageUpdated = false;
    notifyListeners();
    return audioMessage;
  }

  @override
  void dispose() {
    _isDisposed = true;
    repoManager.trialLogger.endTrial();
    scrollController.dispose();
    pageController.dispose();
    _ttsService.removeListener(_onTtsChanged);
    _ttsService.stop();
    super.dispose();
  }
}