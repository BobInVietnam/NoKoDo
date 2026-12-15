import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/modules/practice/practice_details_viewmodel.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:provider/provider.dart';

class WeekPracticeSelectionWindow extends StatelessWidget {
  const WeekPracticeSelectionWindow({super.key});

  Widget _buildLessonCard(BuildContext context, int index) {
    final viewModel = context.read<WeekPracticeLessonViewModel>();
    final settings = context.watch<NokodoSettings>();
    final lesson = viewModel.lessonList[index];
    final name = lesson.name;
    return Padding(
        padding: EdgeInsets.all(6),
        child: ElevatedButton(
          onPressed: () async {
            viewModel.logLessonOpened(lesson);
            if (lesson.type == 0 || lesson.type == 1) {
              final weekPractice = context.read<WeekPracticeViewModel>();
              final launcher = PracticeDetailsViewModel(
                lesson: lesson,
                unitId: weekPractice.unitId,
              );
              if (lesson.type == 1) weekPractice.endReadingTrial();
              try {
                await launcher.startLesson(context);
              } finally {
                launcher.dispose();
                if (lesson.type == 1 && context.mounted) {
                  weekPractice.startReadingTrial(settings.toMap());
                }
              }
            } else {
              viewModel.selectLesson(index);
            }
          },
          style: ElevatedButton.styleFrom(
            elevation: 3.0,
            backgroundColor: settings.backgroundColor,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.0),
              side: const BorderSide(color: Colors.teal, width: 4),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: AdjustableText(
                  name,
                  textAlign: TextAlign.center,
                )
              )
            , ReadContentButton(title: name)
            ]
          ),
        )
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.select((WeekPracticeViewModel vm) => vm.isLoading);
    final lessons = context.select(
      (WeekPracticeLessonViewModel vm) => vm.lessonList,
    );
    final settings = context.watch<NokodoSettings>();
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: settings.backgroundColor,
        borderRadius: BorderRadius.circular(8.0),
        border: Border.all(color: Colors.grey.shade300),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withValues(alpha: 0.1),
            spreadRadius: 1,
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: AdjustableText(
                  "Hãy chọn một trong các dạng bài tập",
                  textAlign: TextAlign.center,
                )
              ),
              ReadContentButton(title: "Hãy chọn một trong các dạng bài tập")
            ],
          ),
          const SizedBox(height: 16),
          Expanded(child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(lessons.length,
                      (index) =>
                      _buildLessonCard(context, index)
              ),
            ),
          ))
        ],
      )
    );
  }
  
}