import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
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
      NokodoSettings settings =
      context.read<NokodoSettings>();
      Map<String, dynamic> customSettings =
      settings.toMap();
      viewModel.repoManager.sendCustomSettings(
        viewModel.unitId,
        customSettings,
      );
      settings.updateFromMap(
        viewModel.repoManager.currentStudent!.settings,
      );
      viewModel.repoManager.sendHighlightList();
      Navigator.pop(context);
    }

    return Scaffold(
      appBar: CustomAppBar(title: viewModel.unitName,
          syncEnabled: false,
          onReturn: (context) => onReturn(context)),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
            Expanded(
              flex: 11,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: WeekPracticeReadingWindow(),
                )
            ),
            Expanded(
              flex: 9,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: WeekPracticeSelectionWindow(),
                )
            )
          ]),
        ),
      ),
    );
  }
}
