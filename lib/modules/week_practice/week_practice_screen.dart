import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_practice_window.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_reading_window.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_selection_window.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:provider/provider.dart';

class WeekPracticeScreen extends StatelessWidget {
  const WeekPracticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<WeekPracticeViewModel>();

    void onReturn(BuildContext context) {
      final viewModel = context.read<WeekPracticeViewModel>();
      if (viewModel.currentLessonIndex != -1) {
        viewModel.quitLesson();
      } else {
        NokodoSettings settings = context.read<NokodoSettings>();
        Map<String, dynamic> customSettings = settings.toMap();
        viewModel.repoManager.sendCustomSettings(
          viewModel.unitId,
          customSettings,
        );
        settings.updateFromMap(viewModel.repoManager.currentStudent!.settings);
        viewModel.repoManager.sendHighlightList();
        Navigator.pop(context);
      }
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: viewModel.unitName,
        syncEnabled: false,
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
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left panel
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeInOut,
                          width: viewModel.isReadingHidden
                              ? 0
                              : constraints.maxWidth * 0.55,
                          child: ClipRect(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: WeekPracticeReadingWindow(),
                            ),
                          ),
                        ),

                        // Right panel automatically expands
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: viewModel.currentLessonIndex != -1
                                ? PageView.builder(
                                    key: ValueKey(viewModel.currentLessonIndex),
                                    controller: viewModel.pageController,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: viewModel.lessonQuestionList.length,
                                    onPageChanged: viewModel.onQuestionPageChanged,
                                    itemBuilder: (context, index) =>
                                        WeekPracticeWindow(
                                          question: viewModel.lessonQuestionList[index],
                                          questionIndex: index,
                                        ),
                                  )
                                : WeekPracticeSelectionWindow(),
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
                    child: _ReadingControls(viewModel: viewModel),
                  ),
                  Expanded(
                    flex: 9,
                    child: viewModel.lessonQuestionList.isEmpty
                        ? const SizedBox.shrink()
                        : _QuestionNavigation(viewModel: viewModel),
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

class _ReadingControls extends StatelessWidget {
  const _ReadingControls({required this.viewModel});

  final WeekPracticeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final isRecording = viewModel.audioRecorder.isRecording;
    final canRead = !viewModel.isLoading && viewModel.paragraphs.isNotEmpty;
    final isReadingParagraph = viewModel.activeTtsMode == TtsMode.paragraph;
    final isReadingAll = viewModel.activeTtsMode == TtsMode.all;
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
          viewModel.isReadingHidden ? 'Hiện bài đọc' : 'Ẩn bài đọc',
          viewModel.isReadingHidden ? Icons.menu_open : Icons.hide_image,
          viewModel.toggleHideReading,
        ),
        button(
          viewModel.areParagraphsMerged ? 'Tách đoạn' : 'Gộp đoạn',
          viewModel.areParagraphsMerged ? Icons.view_agenda : Icons.subject,
          viewModel.isLoading ? null : viewModel.toggleParagraphLayout,
        ),
        button(
          viewModel.isSimplified ? 'Hiện bản đầy đủ' : 'Hiện bản rút gọn',
          viewModel.isSimplified ? Icons.expand : Icons.compress,
          viewModel.isLoading ? null : viewModel.toggleSimplify,
        ),
        button(
          isReadingParagraph ? 'Dừng đọc đoạn' : 'Đọc đoạn đã chọn',
          isReadingParagraph ? Icons.stop : Icons.volume_up,
          canRead ? viewModel.toggleTtsParagraph : null,
          isActive: isReadingParagraph,
        ),
        button(
          isReadingAll ? 'Dừng đọc toàn bài' : 'Đọc toàn bài',
          isReadingAll ? Icons.stop : Icons.record_voice_over,
          canRead ? viewModel.toggleTtsAll : null,
          isActive: isReadingAll,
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

  final WeekPracticeViewModel viewModel;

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
      WeekPracticeViewModel.correct => (Colors.green, 'Correct'),
      WeekPracticeViewModel.incorrect => (Colors.red, 'Wrong'),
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
