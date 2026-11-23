import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_question_input.dart';
import 'package:nodyslexia/models/lesson_question.dart';
import 'package:provider/provider.dart';

class WeekPracticeWindow extends StatelessWidget {
  const WeekPracticeWindow({
    super.key,
    required this.question,
    required this.questionIndex,
    required this.onTextSelected,
  });

  final LessonQuestion question;
  final int questionIndex;
  final ValueChanged<String?> onTextSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      decoration: BoxDecoration(
        color: context.watch<NokodoSettings>().backgroundColor,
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
      child: SingleChildScrollView(
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Center(
                    child: SelectableAdjustableText(
                      question.question,
                      -1,
                      -1,
                      textAlign: TextAlign.center,
                      onTextSelected: (text, _) => onTextSelected(text),
                    ),
                  ),
                ),
                ReadContentButton(title: question.question),
              ],
            ),
            const SizedBox(height: 16),
            QuestionInputSection(
              question: question,
              questionIndex: questionIndex,
              onTextSelected: onTextSelected,
            ),
          ],
        ),
      ),
    );
  }
}
