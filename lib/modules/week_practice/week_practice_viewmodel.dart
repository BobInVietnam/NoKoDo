import 'package:flutter/cupertino.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/dictionary_entry.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/utils/audio_recorder.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';

enum TtsMode { none, paragraph, all, selection }

class WeekPracticeViewModel extends ChangeNotifier {
  final RepoManager repoManager;
  final String unitId;
  final TtsService _ttsService;
  final LocalDatabase _localDatabase;
  final AudioRecorder audioRecorder;

  final ScrollController scrollController = ScrollController();

  final WeekPracticeLessonViewModel lessonViewModel;

  String _unitName = "";
  String _readingTitle = '';
  String _displayContent = "";
  String _content = "abc";
  String _shortContent = "a";
  String _author = "a";
  bool _isLoading = true;
  String? _readingTrialId;

  String get unitName => _unitName;
  String get readingTitle => _readingTitle;
  String get displayContent => _displayContent;
  String get author => _author;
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
  bool _areParagraphsDivided = false;
  String? _currentSelection;
  String? _questionSelection;
  bool _isReadingHidden = false;

  String? get currentSelection => _currentSelection;
  String? get questionSelection => _questionSelection;
  int get currentWordStart => _currentWordStart;
  int get currentWordEnd => _currentWordEnd;
  List<String> get paragraphs => _paragraphs;
  int get selectedParagraphIndex => _selectedParagraphIndex;
  bool get isSimplified => _isSimplified;
  bool get areParagraphsDivided => _areParagraphsDivided;
  bool get isReadingHidden => _isReadingHidden;
  TtsState get ttsState => _ttsService.ttsState;

  //Indicator
  bool _hasReadParagraph = false;
  bool _hasReadAll = false;
  bool _scrolledToBottom = false;
  bool _isUploadingAudio = false;
  bool _isDisposed = false;
  bool _isMessageUpdated = false;
  String _audioMessage = "Đã lưu audio trên CSDL";

  String? unitSyncMessage;
  bool unitLoadFailed = false;

  bool get isLoading => _isLoading;
  bool get scrolledToBottom => _scrolledToBottom;
  bool get hasReadParagraph => _hasReadParagraph;
  bool get hasReadAll => _hasReadAll;
  bool get isUploadingAudio => _isUploadingAudio;
  bool get isMessageUpdated => _isMessageUpdated;
  String get audioMessage => _audioMessage;

  Future<void> _fetchUnitContents(Map<String, dynamic> initialSettings) async {
    _isLoading = true;
    notifyListeners();

    try {
      var offline = false;
      final jsonContent = await repoManager.getUnitDetail(
        unitId,
        onOffline: () => offline = true,
      );
      if (_isDisposed) return;
      if (offline) {
        unitSyncMessage = 'Không thể đồng bộ. Đang dùng bài tập đã lưu.';
      }
      _unitName = jsonContent["name"] as String;
      _readingTitle = jsonContent['readingTitle'] as String? ?? '';
      _content = jsonContent["readingContent"] as String;
      _shortContent = jsonContent["shortenedReadingContent"] as String;
      _author = jsonContent["author"] as String;
      lessonViewModel.setLessons(
        (jsonContent["lessons"] as List).map((map) => Lesson.fromMap(map)).toList(),
      );

      _displayContent = _content;
      startReadingTrial(initialSettings);
    } catch (e) {
      debugPrint("Error fetching lessons: $e");
      unitLoadFailed = true;
      unitSyncMessage = 'Không thể tải bài tập. Không có dữ liệu đã lưu.';
    } finally {
      if (!_isDisposed) {
        _displayContent = _content;
        _refreshParagraphs();
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void startReadingTrial(Map<String, dynamic> initialSettings) {
    final logger = repoManager.trialLogger;
    if (_isDisposed || logger.currentTrial != null) return;

    _readingTrialId = logger.startTrial(
      trialType: 'READING',
      trialCode: 'r',
      trialName: unitName,
    )?.trialId;
    logger.logEvent(
      eventType: 'STIMULUS_SHOWN',
      eventCode: 'shown',
      payload: {
        'content': _displayContent,
        'initialSettings': initialSettings,
      },
    );
  }

  void endReadingTrial() {
    final logger = repoManager.trialLogger;
    if (_readingTrialId == null ||
        logger.currentTrial?.trialId != _readingTrialId) {
      return;
    }
    _readingTrialId = null;
    logger.endTrial();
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
    required Map<String, dynamic> initialSettings,
  }) : lessonViewModel = WeekPracticeLessonViewModel(repoManager.trialLogger) {
    scrollController.addListener(_onScroll);
    _fetchUnitContents(initialSettings);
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

  void toggleTtsSelection({String? selection}) {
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
      if (selection != null) {
        _currentTtsMode = TtsMode.selection;
        repoManager.trialLogger.logEvent(
          eventType: 'TTS_START',
          eventCode: 'ttsstart',
          payload: {'content': selection},
        );
        _ttsService.speak(
          selection,
          onComplete: () {
            handleStopReading();
          },
        );
        notifyListeners();
      } else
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
    _areParagraphsDivided = !_areParagraphsDivided;
    repoManager.trialLogger.logEvent(
      eventType: 'TOGGLE_PARAGRAPH_DIVIDE',
      eventCode: 'pgdivide',
      payload: {'state': _areParagraphsDivided},
    );
    _refreshParagraphs();
  }

  void toggleSimplify() {
    _isSimplified = !_isSimplified;
    _displayContent = _isSimplified ? _shortContent : _content;
    repoManager.trialLogger.logEvent(
      eventType: 'TOGGLE_SIMPLIFICATION',
      eventCode: 'simplify',
      payload: {'state': _isSimplified},
    );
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
    if (!_areParagraphsDivided && _displayContent.trim().isNotEmpty) {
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

  Future<DictionaryEntry?> getWordDefinition({String? selection}) async {
    final text = (selection ?? _currentSelection)?.trim();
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
    final text = _currentSelection?.trim().toLowerCase();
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

  void updateQuestionSelection(String? text) {
    final trimmed = text?.trim();
    final selection = trimmed == null || trimmed.isEmpty ? null : trimmed;
    if (_questionSelection == selection) {
      debugPrint("READING: Removed selection");
      return;
    }
    _questionSelection = selection;
    debugPrint("READING: Current question selection: $questionSelection");
    notifyListeners();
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

  String toggleSnackbarMessage() {
    _isMessageUpdated = false;
    notifyListeners();
    return audioMessage;
  }

  @override
  void dispose() {
    _isDisposed = true;
    endReadingTrial();
    scrollController.dispose();
    lessonViewModel.dispose();
    _ttsService.removeListener(_onTtsChanged);
    _ttsService.stop();
    super.dispose();
  }
}