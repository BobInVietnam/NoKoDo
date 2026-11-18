import 'package:flutter/cupertino.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/utils/audio_recorder.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:path/path.dart';

enum TtsMode { none, paragraph, all, selection }

class WeekPracticeViewModel extends ChangeNotifier {
  final RepoManager repoManager;
  final String unitId;
  final TtsService _ttsService;
  final LocalDatabase _localDatabase;
  final AudioRecorder audioRecorder;

  final ScrollController scrollController = ScrollController();

  String _unitName = "";
  String _displayContent = "";
  String _content = "abc";
  String _shortContent = "a";
  String _author = "a";
  List<Lesson> _lessonList = [];
  bool _isLoading = true;

  //Reading stuffs
  int _currentWordStart = -1;
  int _currentWordEnd = -1;
  int _currentOffset = 0;
  bool _isReadingContent = false;
  List<String> _paragraphs = List.empty();
  int _selectedParagraphIndex = 0;
  bool _isSimplified = false;
  String? _currentSelection;

  String get unitName => _unitName;
  String get displayContent => _displayContent;
  String get author => _author;
  List<Lesson> get lessonList => _lessonList;
  TtsMode _currentTtsMode = TtsMode.none;

  bool _hasReadParagraph = false;
  bool _hasReadAll = false;
  bool _scrolledToBottom = false;
  bool _isUploadingAudio = false;
  bool _isMessageUpdated = false;
  String _audioMessage = "Đã lưu audio trên CSDL";

  String? get currentSelection => _currentSelection;
  int get currentWordStart => _currentWordStart;
  int get currentWordEnd => _currentWordEnd;
  List<String> get paragraphs => _paragraphs;
  int get selectedParagraphIndex => _selectedParagraphIndex;
  bool get isSimplified => _isSimplified;
  TtsState get ttsState => _ttsService.ttsState;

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

  // TTS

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

  // Paragraphs
  void toggleSimplify() {
    _isSimplified = !_isSimplified;
    if (_isSimplified) {
      _displayContent = _shortContent;
      _extractParagraphs(_displayContent);
    } else {
      _displayContent = _content;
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

  // Recording

  void toggleRecording() {
    if (audioRecorder.isRecording) {
      stopRecorder();
    } else {
      startRecorder();
    }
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
    final audioFile = await audioRecorder.stop(); // XFile?
    repoManager.trialLogger.logEvent(
      eventType: "RECORD_END",
      eventCode: "recordend",
      payload: {},
    );
    _isUploadingAudio = true;
    notifyListeners();
    try {
      if (audioFile == null) throw Exception('Recording failed');
      await repoManager.sendAudioFile(audioFile);
      _isUploadingAudio = false;
      _audioMessage = "Đã lưu audio trên CSDL";
      _isMessageUpdated = true;
      notifyListeners();
    } catch (e) {
      _isUploadingAudio = false;
      _isMessageUpdated = true;
      _audioMessage = "Lỗi: $e";
      notifyListeners();
    }
  }

  String toggleSnackbarMessage() {
    _isMessageUpdated = false;
    notifyListeners();
    return audioMessage;
  }

  @override
  void dispose() {
    repoManager.trialLogger.endTrial();
    scrollController.dispose();
    _ttsService.removeListener(_onTtsChanged);
    _ttsService.stop();
    super.dispose();
  }
}