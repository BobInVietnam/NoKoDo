import 'dart:async';
import 'dart:math';
import 'package:flutter/widgets.dart';

import '../../data/repository_manager.dart';
import '../../utils/answer_sound.dart';

enum GameState { START, COUNTDOWN, IN_PROGRESS, FINISHED }

class LetterSearchViewModel extends ChangeNotifier {
  static const List<Map<String, dynamic>> defaultMockContent = [
    {
      "height": 7,
      "width": 9,
      "target": "d",
      "noise": ["b", "p", "q"],
      "chance": 0.35,
      "gap": 0,
      "spacing": 0.0,
      "size": 42.0,
    },
    {
      "height": 7,
      "width": 9,
      "target": "t",
      "noise": ["f", "l", "i"],
      "chance": 0.40,
      "gap": 0,
      "spacing": 6.0,
      "size": 28.0,
    },
    {
      "height": 7,
      "width": 9,
      "target": "n",
      "noise": ["u", "m", "h"],
      "chance": 0.45,
      "gap": 0,
      "spacing": 2.0,
      "size": 56.0,
    },
    {
      "height": 5,
      "width": 7,
      "target": "ă",
      "noise": ["a", "ã", "â"],
      "chance": 0.80,
      "gap": 0,
      "spacing": 1.0,
      "size": 40.0,
    },
    {
      "height": 5,
      "width": 11,
      "target": "ê",
      "noise": ["ẽ", "è", "é"],
      "chance": 0.80,
      "gap": 0,
      "spacing": 3.0,
      "size": 66.0,
    },
  ];

  final List<Map<String, dynamic>> _content;
  final String lessonId;
  final String lessonName;
  final String unitId;
  final RepoManager? repoManager;
  bool _resultSubmitted = false;
  bool _exitResultSubmitted = false;
  Future<void>? _pendingResultUpload;

  int _currentRound = 0;
  int _totalRounds = 0;
  GameState _currentState = GameState.START;

  List<Map<String, dynamic>> _results = [];
  List<List<String>> _displayGrid = List.generate(7, (_) => List.filled(9, ""));

  int _countdownSeconds = 3;
  Timer? _countdownTimer;
  String _target = "";

  double _elapsedSeconds = 0.0;
  Timer? _gameTimer;
  Timer? _roundAdvanceTimer;
  String? _trialId;

  int _attempts = 0;
  String? _feedbackMessage;
  int _targetRow = 0;
  int _targetCol = 0;
  int _hintRequested = 0;

  // Getters
  int get currentRound => _currentRound;
  int get totalRound => _totalRounds;
  List<List<String>> get displayGrid => _displayGrid;
  GameState get currentState => _currentState;
  int get countdownSeconds => _countdownSeconds;
  String get target => _target;
  double get elapsedSeconds => _elapsedSeconds;
  int get attempts => _attempts;
  String? get feedbackMessage => _feedbackMessage;
  List<Map<String, dynamic>> get results => _results;
  double get currentSpacing =>
      (_content[_currentRound]['spacing'] as num?)?.toDouble() ?? 4.0;
  double get currentSize =>
      (_content[_currentRound]['size'] as num?)?.toDouble() ?? 22.0;
  int get currentGridHeight => _content[_currentRound]['height'] as int;
  int get currentGridWidth => _content[_currentRound]['width'] as int;
  int get currentGap => (_content[_currentRound]['gap'] as num?)?.toInt() ?? 0;
  int get hintRequested => _hintRequested;
  int get targetRow => _targetRow;
  int get targetCol => _targetCol;

  // 5x5 window centered on the target, pushed back inside the grid at edges/corners
  int get hintRowStart =>
      (_targetRow - 2).clamp(0, max(0, currentGridHeight - 5)).toInt();
  int get hintColStart =>
      (_targetCol - 2).clamp(0, max(0, currentGridWidth - 5)).toInt();

  bool isInHintArea(int r, int c) =>
      _hintRequested > 0 &&
      r >= hintRowStart &&
      r < hintRowStart + 5 &&
      c >= hintColStart &&
      c < hintColStart + 5;

  bool isTargetHint(int r, int c) =>
      _hintRequested == 2 &&
      r == targetRow &&
      c == targetCol;

  void requestHint() {
    if (_currentState != GameState.IN_PROGRESS) return;
    _hintRequested++;
    notifyListeners();
    repoManager?.trialLogger.logEvent(
      eventType: 'HINT_REQUESTED',
      eventCode: 'hint',
      payload: {"hintLevel" : hintRequested},
    );
  }

  LetterSearchViewModel({
    List<Map<String, dynamic>>? content,
    required this.lessonId,
    required this.lessonName,
    required this.unitId,
    this.repoManager,
  }) : _content = content ?? defaultMockContent {
    _totalRounds = _content.length;
    startGame();
  }

  Future<void> syncLessonResultIfCompleted({bool onExit = false}) async {
    final repository = repoManager;
    if (_currentState != GameState.FINISHED ||
        repository == null ||
        (onExit ? _exitResultSubmitted : _resultSubmitted)) {
      return;
    }

    if (onExit) {
      _exitResultSubmitted = true;
    } else {
      _resultSubmitted = true;
    }
    final previous = _pendingResultUpload;
    final results = List<Map<String, dynamic>>.of(_results);
    final upload = () async {
      if (previous != null) await previous;
      try {
        await repository.sendLessonResult(lessonId, {
          'completed': true,
          'results': results,
        }, unitId: unitId);
      } catch (error) {
        debugPrint('Letter Search lesson result sync failed: $error');
      }
    }();
    _pendingResultUpload = upload;
    await upload;
  }

  void startGame() {
    _currentRound = 0;
    _results = [];
    _resultSubmitted = false;
    _exitResultSubmitted = false;
    _trialId = repoManager?.trialLogger.startTrial(
      trialType: 'LETTER_SEARCH',
      trialCode: 's',
      trialName: lessonName,
    )?.trialId;
    _startCountdown();
  }

  void _startCountdown() {
    _currentState = GameState.COUNTDOWN;
    _countdownSeconds = 3;
    _feedbackMessage = null;
    notifyListeners();

    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdownSeconds > 1) {
        _countdownSeconds--;
        notifyListeners();
      } else {
        timer.cancel();
        _startRound();
      }
    });
  }

  void _startRound() {
    _currentState = GameState.IN_PROGRESS;
    _attempts = 0;
    _elapsedSeconds = 0.0;
    _feedbackMessage = null;
    _hintRequested = 0;
    _loadSymbols();

    _gameTimer?.cancel();
    _gameTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      _elapsedSeconds += 0.1;
      notifyListeners();
    });
  }

  void _loadSymbols() {
    final currentRoundData = _content[_currentRound];
    _target = currentRoundData['target'] as String;
    final int gap = currentGap;
    final double chance =
        (currentRoundData['chance'] as num?)?.toDouble() ?? 0.35;
    final List<String> noiseList = List<String>.from(
      currentRoundData['noise'] as List,
    );

    final Random random = Random();
    _displayGrid = List.generate(
      currentGridHeight,
      (_) => List.filled(currentGridWidth, ""),
    );

    if (gap == 0) {
      int targetRow = random.nextInt(currentGridHeight);
      int targetCol = random.nextInt(currentGridWidth);
      _displayGrid[targetRow][targetCol] = target;
      _targetRow = targetRow;
      _targetCol = targetCol;

      for (int r = 0; r < currentGridHeight; r++) {
        for (int c = 0; c < currentGridWidth; c++) {
          if (r == targetRow && c == targetCol) continue;
          if (random.nextDouble() < chance) {
            String selectedNoise = noiseList[random.nextInt(noiseList.length)];
            _displayGrid[r][c] = selectedNoise;
          }
        }
      }
    } else {
      List<int> validIndices = [];
      int totalCells = currentGridHeight * currentGridWidth;
      for (int i = 0; i < totalCells; i += (gap + 1)) {
        validIndices.add(i);
      }

      if (validIndices.isNotEmpty) {
        int targetIndex = validIndices[random.nextInt(validIndices.length)];
        _targetRow = targetIndex ~/ currentGridWidth;
        _targetCol = targetIndex % currentGridWidth;

        for (int idx in validIndices) {
          int r = idx ~/ currentGridWidth;
          int c = idx % currentGridWidth;
          if (idx == targetIndex) {
            _displayGrid[r][c] = target;
          } else {
            String selectedNoise = noiseList[random.nextInt(noiseList.length)];
            _displayGrid[r][c] = selectedNoise;
          }
        }
      }
    }
    notifyListeners();

    if (repoManager != null) {
      repoManager!.trialLogger.logEvent(
        eventType: 'STIMULUS_SHOWN',
        eventCode: 'shown',
        payload: {
          'layout': _displayGrid,
          'x': 16.0,
          'y': 120.0,
          'w': 320.0,
          'h': 320.0,
          'target': _target,
          'noise': noiseList,
          'rowNum': currentGridHeight,
          'colNum': currentGridWidth,
          'textSize': currentSize,
          'textSpacing': currentSpacing,
          'randomMode': currentGap == 0,
          'randomChance': currentGap == 0 ? chance : null,
          'generationSkip': currentGap != 0 ? currentGap : null,
        },
      );
    }
  }

  void handleCellTap(int row, int col, [double tapX = 0.0, double tapY = 0.0]) {
    if (_currentState != GameState.IN_PROGRESS ||
        _roundAdvanceTimer?.isActive == true) {
      return;
    }

    final tappedChar = _displayGrid[row][col];

    if (tappedChar == target) {
      _attempts++;
      _feedbackMessage = "Chính xác!";
      unawaited(playAnswerSound(true));
      _gameTimer?.cancel();
      notifyListeners();

      repoManager?.trialLogger.logEvent(
        eventType: 'CORRECT_LETTER',
        eventCode: 'correct',
        payload: {
          'response': tappedChar,
          'x': tapX,
          'y': tapY,
          'coordRow': row + 1,
          'coordCol': col + 1,
        },
      );

      _results.add({
        "round": _currentRound + 1,
        "target": target,
        "time": _elapsedSeconds,
        "attempts": _attempts,
      });

      _roundAdvanceTimer = Timer(const Duration(milliseconds: 1200), () {
        if (_currentRound + 1 < _totalRounds) {
          _currentRound++;
          _startCountdown();
        } else {
          _currentState = GameState.FINISHED;
          closeTrial();
          unawaited(syncLessonResultIfCompleted());
          notifyListeners();
        }
      });
    } else {
      if (tappedChar.isNotEmpty) {
        _attempts++;
        _feedbackMessage = "Sai rồi! Hãy tìm tiếp.";
        unawaited(playAnswerSound(false));
        notifyListeners();

        repoManager?.trialLogger.logEvent(
          eventType: 'INCORRECT_LETTER',
          eventCode: 'incorrect',
          payload: {
            'response': tappedChar,
            'x': tapX,
            'y': tapY,
            'coordRow': row + 1,
            'coordCol': col + 1,
          },
        );
      }
    }
  }

  void closeTrial() {
    _countdownTimer?.cancel();
    _gameTimer?.cancel();
    _roundAdvanceTimer?.cancel();
    final logger = repoManager?.trialLogger;
    if (_trialId != null && logger?.currentTrial?.trialId == _trialId) {
      final completed = _currentState == GameState.FINISHED;
      _trialId = null;
      logger!.endTrial(validTrial: completed, interrupted: !completed);
    }
  }

  @override
  void dispose() {
    unawaited(syncLessonResultIfCompleted(onExit: true));
    closeTrial();
    super.dispose();
  }
}
