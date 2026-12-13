import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/customwigdets/dictionary_entry_display.dart';
import 'package:nodyslexia/modules/settings/settings_screen.dart';
import 'package:nodyslexia/modules/settings/settings_viewmodel.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_practice_window.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_reading_window.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_selection_window.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:provider/provider.dart';

class WeekPracticeScreen extends StatefulWidget {
  const WeekPracticeScreen({super.key});

  @override
  State<WeekPracticeScreen> createState() => _WeekPracticeScreenState();
}

class _WeekPracticeScreenState extends State<WeekPracticeScreen> {
  Map<String, dynamic>? _settingsBeforeOpening;

  bool _expandReading = false;

  bool get _showSettings => _settingsBeforeOpening != null;

  void _closeSettings(BuildContext context) {
    final before = _settingsBeforeOpening;
    if (before == null) return;

    final after = context.read<NokodoSettings>().toMap();
    setState(() => _settingsBeforeOpening = null);
    context.read<WeekPracticeViewModel>().repoManager.trialLogger.logEvent(
      eventType: 'SETTINGS_CHANGED',
      eventCode: 'settings',
      payload: {'from': before, 'to': after},
    );
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(
          value: context.read<WeekPracticeViewModel>().lessonViewModel,
        ),
        ChangeNotifierProvider(
          create: (context) => SettingsViewModel(
            settings: context.read<NokodoSettings>(),
            ttsService: context.read<TtsService>(),
          ),
        ),
      ],
      child: Builder(builder: _buildScaffold),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final viewModel = context.watch<WeekPracticeViewModel>();
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final message = viewModel.unitSyncMessage;
    if (message != null) {
      viewModel.unitSyncMessage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      });
    }

    if (viewModel.unitLoadFailed) {
      return Scaffold(
        appBar: CustomAppBar(title: 'Bài tập tuần', hideSettings: true),
        body: const Center(child: Text('Không có bài tập đã lưu trên thiết bị.')),
      );
    }

    void onReturn(BuildContext context) {
      if (_showSettings) {
        _closeSettings(context);
        return;
      }
      final viewModel = context.read<WeekPracticeViewModel>();
      final lessonViewModel = context.read<WeekPracticeLessonViewModel>();
      if (lessonViewModel.currentLessonIndex != -1) {
        viewModel.updateQuestionSelection(null);
        lessonViewModel.quitLesson();
      } else {
        final student = viewModel.repoManager.currentStudent;
        if (student == null) {
          Navigator.pop(context);
          return;
        }
        NokodoSettings settings = context.read<NokodoSettings>();
        Map<String, dynamic> customSettings = settings.toMap();
        unawaited(
          viewModel.repoManager
              .sendCustomSettings(viewModel.unitId, customSettings)
              .catchError((Object error) {
                debugPrint('Unable to sync unit settings: $error');
              }),
        );
        settings.updateFromMap(student.settings);
        unawaited(
          viewModel.repoManager.sendHighlightList().catchError((Object error) {
            debugPrint('Unable to sync highlights: $error');
          }),
        );
        Navigator.pop(context);
      }
    }

    return Scaffold(
      appBar: isKeyboardOpen
          ? null
          : CustomAppBar(
              title: viewModel.unitName,
              syncEnabled: false,
              onSettingsToggled: (_) {
                if (_showSettings) {
                  _closeSettings(context);
                } else {
                  final before = context.read<NokodoSettings>().toMap();
                  setState(() => _settingsBeforeOpening = before);
                }
                viewModel.updateQuestionSelection(null);
              },
              onReturn: (context) => onReturn(context),
            ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final expandReading = _expandReading && !_showSettings;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left panel
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          width: (viewModel.isReadingHidden || isKeyboardOpen) &&
                                  !_showSettings
                              ? 0
                              : constraints.maxWidth * (expandReading ? 1 : 0.55),
                          child: ClipRect(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: WeekPracticeReadingWindow(),
                            ),
                          ),
                        ),

                        // Right panel automatically expands
                        Expanded(
                          child: Offstage(
                            offstage: expandReading,
                            child: ExcludeFocus(
                              excluding: expandReading,
                              child: LayoutBuilder(
                                builder: (context, rightConstraints) {
                                  final splitWidth = constraints.maxWidth * 0.45;
                                  return ClipRect(
                                    child: OverflowBox(
                                      alignment: Alignment.centerRight,
                                      minWidth: splitWidth,
                                      maxWidth: rightConstraints.maxWidth.clamp(
                                        splitWidth,
                                        constraints.maxWidth,
                                      ),
                                      child: Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: IndexedStack(
                                            index: _showSettings ? 1 : 0,
                                            sizing: StackFit.expand,
                                            children: [
                                              Consumer<WeekPracticeLessonViewModel>(
                                                builder: (context, lessonViewModel, child) {
                                                  return ExcludeFocus(
                                                    excluding: _showSettings,
                                                    child: lessonViewModel.currentLessonIndex != -1
                                                        ? PageView.builder(
                                                            key: ValueKey(lessonViewModel.currentLessonIndex),
                                                            controller: lessonViewModel.pageController,
                                                            physics: const NeverScrollableScrollPhysics(),
                                                            itemCount: lessonViewModel.lessonQuestionList.length,
                                                            onPageChanged: (index) {
                                                              viewModel.updateQuestionSelection(null);
                                                              lessonViewModel.onQuestionPageChanged(index);
                                                            },
                                                            itemBuilder: (context, index) =>
                                                                WeekPracticeWindow(
                                                                  question: lessonViewModel.lessonQuestionList[index],
                                                                  questionIndex: index,
                                                                  onTextSelected: (text) {
                                                                    if (!_showSettings &&
                                                                        index == lessonViewModel.currentQuestionIndex) {
                                                                      viewModel.updateQuestionSelection(text);
                                                                    }
                                                                  },
                                                                ),
                                                          )
                                                        : WeekPracticeSelectionWindow(),
                                                  );
                                                },
                                              ),
                                              if (_showSettings)
                                                SettingsControls(
                                                  additionalSection: _ReadingSupport(
                                                    viewModel: viewModel,
                                                  ),
                                                ),
                                            ],
                                          ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 11,
                    child: _ReadingControls(
                      viewModel: viewModel,
                      showSettings: _showSettings,
                      expandReading: _expandReading,
                      onToggleLeft: () {
                        if (viewModel.isReadingHidden) viewModel.toggleHideReading();
                        setState(() => _expandReading = !_expandReading);
                      },
                      onToggleRight: () {
                        setState(() => _expandReading = false);
                        viewModel.toggleHideReading();
                      },

                    ),
                  ),
                  Expanded(
                    flex: 9,
                    child: _showSettings
                        ? const Center(child: RestorePreferredSettingsButton())
                        : Consumer<WeekPracticeLessonViewModel>(
                            builder: (context, lessonViewModel, child) =>
                                lessonViewModel.lessonQuestionList.isEmpty
                                ? const SizedBox.shrink()
                                : _QuestionNavigation(viewModel: lessonViewModel),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showDefinition(
  BuildContext context,
  WeekPracticeViewModel viewModel,
  String selection,
) async {
  final entry = await viewModel.getWordDefinition(selection: selection);
  if (!context.mounted) return;
  DictionaryDetailDialog.show(context, entry, viewModel.ttsService);
}

class _ReadingSupport extends StatelessWidget {
  const _ReadingSupport({required this.viewModel});

  final WeekPracticeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NokodoSettings>();
    final textTheme = Theme.of(context).textTheme;
    final canRead = !viewModel.isLoading && viewModel.paragraphs.isNotEmpty;
    final hasSelection = canRead &&
        (viewModel.currentSelection?.trim().isNotEmpty ?? false);
    final isHighlighted = viewModel.isSelectionHighlighted(settings);
    final ttsMode = viewModel.activeTtsMode;
    const backgroundColor = Colors.white;

    Widget button(
      String label,
      IconData icon,
      VoidCallback? onPressed, {
      bool highlighted = false,
    }) {
      return ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          elevation: 3,
          backgroundColor: highlighted
              ? Color.alphaBlend(
                  Colors.teal.withValues(alpha: 0.18),
                  backgroundColor,
                )
              : backgroundColor,
          disabledBackgroundColor: backgroundColor,
          foregroundColor: Colors.black,
          disabledForegroundColor: Colors.black,
          padding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.teal, width: 4),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: textTheme.displayMedium),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Hỗ trợ đọc',
          style: textTheme.displayMedium!.copyWith(
            fontSize: 36,
            color: Colors.teal[800],
          ),
        ),
        const SizedBox(height: 15),
        Text('Toàn văn bản', style: textTheme.displayMedium),
        const SizedBox(height: 8),
        button(
          viewModel.isSimplified ? 'Hiện bản đầy đủ' : 'Hiện bản rút gọn',
          viewModel.isSimplified ? Icons.expand : Icons.compress,
          viewModel.isLoading ? null : viewModel.toggleSimplify,
          highlighted: viewModel.isSimplified,
        ),
        const SizedBox(height: 8),
        button(
          viewModel.areParagraphsDivided ? 'Hiện toàn bộ' : 'Hiện theo đoạn',
          viewModel.areParagraphsDivided ?  Icons.subject : Icons.view_agenda,
          viewModel.isLoading ? null : viewModel.toggleParagraphLayout,
          highlighted: viewModel.areParagraphsDivided,
        ),
        const SizedBox(height: 8),
        button(
          ttsMode == TtsMode.all ? 'Dừng đọc toàn bài' : 'Đọc toàn bài',
          ttsMode == TtsMode.all ? Icons.stop : Icons.volume_up,
          canRead ? viewModel.toggleTtsAll : null,
          highlighted: ttsMode == TtsMode.all,
        ),
        const SizedBox(height: 8),
        button(
          ttsMode == TtsMode.paragraph
              ? 'Dừng đọc đoạn'
              : 'Đọc đoạn hiện tại',
          ttsMode == TtsMode.paragraph ? Icons.stop : Icons.volume_down,
          canRead ? viewModel.toggleTtsParagraph : null,
          highlighted: ttsMode == TtsMode.paragraph,
        ),
        const SizedBox(height: 15),
        Text('Đoạn được lựa chọn', style: textTheme.displayMedium),
        const SizedBox(height: 8),
        Text(
          'Hãy bấm và giữ trong đoạn văn và di tay để lựa chọn cụm từ nhé',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        button(
          ttsMode == TtsMode.selection ? 'Dừng đọc cụm từ' : 'Đọc cụm từ',
          ttsMode == TtsMode.selection ? Icons.stop : Icons.volume_down,
          hasSelection ? viewModel.toggleTtsSelection : null,
          highlighted: ttsMode == TtsMode.selection,
        ),
        const SizedBox(height: 8),
        button(
          'Tra nghĩa',
          Icons.search,
          hasSelection
              ? () => _showDefinition(context, viewModel, viewModel.currentSelection!)
              : null,
        ),
        const SizedBox(height: 8),
        button(
          isHighlighted ? 'Bỏ tô sáng' : 'Tô sáng',
          isHighlighted ? Icons.format_clear : Icons.draw,
          hasSelection
              ? () => viewModel.toggleSelectionHighlight(settings)
              : null,
          highlighted: isHighlighted,
        ),
      ],
    );
  }
}

class _ReadingControls extends StatelessWidget {
  const _ReadingControls({
    required this.viewModel,
    required this.showSettings,
    required this.expandReading,
    required this.onToggleLeft,
    required this.onToggleRight,
  });



  final bool showSettings;
  final bool expandReading;
  final VoidCallback onToggleLeft;
  final VoidCallback onToggleRight;

  final WeekPracticeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final isReadingHidden = viewModel.isReadingHidden && !showSettings;
    final isRecording = viewModel.audioRecorder.isRecording;
    final isReadingSelection = viewModel.activeTtsMode == TtsMode.selection;
    final (hasHint, isHintVisible) = context.select(
      (WeekPracticeLessonViewModel vm) => (vm.hasHint, vm.activeHints.isNotEmpty),
    );
    final selection = viewModel.questionSelection ??
        (isReadingHidden || viewModel.isLoading
            ? null
            : viewModel.currentSelection?.trim());
    final buttonStyle = ElevatedButton.styleFrom(
      shape: const CircleBorder(),
      padding: const EdgeInsets.all(12),
      backgroundColor: Colors.grey[300],
      foregroundColor: Colors.black54,
      elevation: 2,
    );

    Widget button(
      String label,
      IconData icon,
      VoidCallback? onPressed, {
      bool isActive = false,
    }) {
      return Tooltip(
        message: label,
        child: ElevatedButton(
          style: isActive
              ? buttonStyle.copyWith(
                  backgroundColor: const WidgetStatePropertyAll(Colors.red),
                  foregroundColor: const WidgetStatePropertyAll(Colors.white),
                )
              : buttonStyle,
          onPressed: onPressed,
          child: Icon(icon, size: 36, semanticLabel: label),
        ),
      );
    }

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 4,
      runSpacing: 4,
      children: [
        button(
          expandReading && !showSettings ? 'Chia đôi màn hình' : 'Mở rộng bài đọc',
          expandReading && !showSettings ? Icons.fullscreen_exit : Icons.fullscreen,
          showSettings ? null : onToggleLeft,
        ),
        button(
          isReadingHidden ? 'Hiện bài đọc' : 'Ẩn bài đọc',
          isReadingHidden ? Icons.menu_open : Icons.hide_image,
          showSettings ? null : onToggleRight,
        ),
        button(
          isHintVisible ? 'Ẩn gợi ý' : 'Gợi ý',
          isHintVisible ? Icons.lightbulb : Icons.lightbulb_outline,
          hasHint ? context.read<WeekPracticeLessonViewModel>().toggleHint : null,
        ),
        button(
          isReadingSelection ? 'Dừng đọc cụm từ' : 'Đọc cụm từ',
          isReadingSelection ? Icons.stop : Icons.volume_down,
          isReadingSelection || (selection?.isNotEmpty ?? false)
              ? () => viewModel.toggleTtsSelection(selection: selection)
              : null,
          isActive: isReadingSelection,
        ),
        button(
          'Giải nghĩa',
          Icons.search,
          selection == null || selection.isEmpty
              ? null
              : () => _showDefinition(context, viewModel, selection),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(
              isRecording ? 'Dừng ghi âm' : 'Ghi âm',
              isRecording ? Icons.stop_circle : Icons.mic,
              viewModel.isUploadingAudio
                  ? null
                  : () async {
                      final message = await viewModel.toggleRecording();
                      if (message == null || !context.mounted) return;
                      if (ModalRoute.of(context)?.isCurrent == false) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(message)),
                      );
                    },
              isActive: isRecording,
            ),
            if (isRecording) ...[
              const SizedBox(width: 4),
              const _RecordingDuration(),
            ],
          ],
        ),
      ],
    );
  }
}

class _RecordingDuration extends StatefulWidget {
  const _RecordingDuration();

  @override
  State<_RecordingDuration> createState() => _RecordingDurationState();
}

class _RecordingDurationState extends State<_RecordingDuration> {
  final _stopwatch = Stopwatch();
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final elapsed = _stopwatch.elapsed;
    final minutes = elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return Text('$minutes:$seconds');
  }
}

class _QuestionNavigation extends StatelessWidget {
  const _QuestionNavigation({required this.viewModel});

  final WeekPracticeLessonViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    const dotsPerRow = 12;
    final answers = viewModel.answerList;
    final currentIndex = viewModel.currentQuestionIndex;

    final buttonStyle = ElevatedButton.styleFrom(
      shape: const CircleBorder(),
      padding: const EdgeInsets.all(12),
      backgroundColor: Colors.grey[300],
      foregroundColor: Colors.black54,
      elevation: 2,
    );

    return Row(
      children: [
        ElevatedButton(
          style: buttonStyle,
          onPressed: currentIndex > 0
              ? () => viewModel.goToQuestion(currentIndex - 1)
              : null,
          child: const Icon(Icons.chevron_left, size: 36, semanticLabel: 'Previous question'),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var start = 0; start < answers.length; start += dotsPerRow)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (var index = start;
                        index < start + dotsPerRow && index < answers.length;
                        index++)
                      _progressDot(index, answers[index].status),
                  ],
                ),
            ],
          ),
        ),
        ElevatedButton(
          style: buttonStyle,
          onPressed: currentIndex < answers.length - 1
              ? () => viewModel.goToQuestion(currentIndex + 1)
              : null,
          child: const Icon(Icons.chevron_right, size: 36, semanticLabel: 'Next question'),
        ),
      ],
    );
  }

  Widget _progressDot(int index, int status) {
    final (color, label) = switch (status) {
      WeekPracticeLessonViewModel.correct => (Colors.green, 'Correct'),
      WeekPracticeLessonViewModel.incorrect => (Colors.red, 'Wrong'),
      _ => (Colors.grey, 'Undone'),
    };
    final isCurrent = index == viewModel.currentQuestionIndex;
    return Semantics(
      label: 'Question ${index + 1}, $label',
      selected: isCurrent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: SizedBox.square(
          dimension: 8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: isCurrent ? Colors.blue : color,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
