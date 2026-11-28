import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:provider/provider.dart';

class WeekPracticeReadingWindow extends StatelessWidget {
  const WeekPracticeReadingWindow({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<WeekPracticeViewModel>();
    final activeHints = context.select(
      (WeekPracticeLessonViewModel vm) => vm.activeHints,
    );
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
      child: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        controller: viewModel.scrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (viewModel.readingTitle.trim().isNotEmpty)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: SelectableAdjustableText(
                      viewModel.readingTitle,
                      -1,
                      -1,
                      textAlign: TextAlign.center,
                      fontSizeOffset: 6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  ReadContentButton(title: viewModel.readingTitle),
                ],
              ),
            const SizedBox(height: 12),
            ...List.generate(viewModel.paragraphs.length, (
              index,
              ) {
            final isSelected =
                index == viewModel.selectedParagraphIndex;
            final paragraphText = viewModel.paragraphs[index];

            return GestureDetector(
              onTap: () {
                viewModel.selectParagraph(index);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(vertical: 4.0),
                padding: const EdgeInsets.all(12.0),
                decoration: BoxDecoration(
                  color:
                  isSelected
                      ? context
                      .watch<NokodoSettings>()
                      .backgroundColor
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8.0),
                  border: Border.all(
                    color:
                    isSelected
                        ? Colors.teal
                        : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(width: 8),
                      Expanded(
                        child: Opacity(
                          opacity: isSelected ? 1.0 : 0.6,
                          child: SelectableAdjustableText(
                            paragraphText,
                            isSelected
                                ? viewModel.currentWordStart
                                : -1,
                            isSelected
                                ? viewModel.currentWordEnd
                                : -1,
                            textAlign: TextAlign.justify,
                            temporaryHighlights: activeHints,
                            onTextSelected: (selection, offset) {
                              if (isSelected) {
                                viewModel.updateSelection(
                                  selection,
                                  offset,
                                );
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          viewModel.selectParagraph(index);
                        },
                        child: Container(
                          width: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color:
                            isSelected
                                ? Colors.teal
                                : Colors.grey.shade400,
                            borderRadius: BorderRadius.circular(
                              6.0,
                            ),
                          ),
                          child: Icon(
                            isSelected
                                ? Icons.check
                                : Icons.circle_outlined,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          ],
        ),
      ),
    );
  }

}