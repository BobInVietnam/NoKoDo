import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/menu_button.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/modules/practice/unit/unit_selection_screen.dart';
import 'package:provider/provider.dart';


class LessonOrCategoryScreen extends StatelessWidget {
  const LessonOrCategoryScreen({super.key});

  // Reuses the already-fetched unit instead of fetching it again
  void _openCategories(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider(
          create: (BuildContext context) {  },
          child: const UnitSelectionScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final buttons = <Widget>[
      MenuButton(
        icon: Icons.topic_outlined,
        label: 'Học tập theo\ntuần/chủ đề',
        verticalPadding: 60,
        expand: true,
        onPressed: () => _openCategories(context)
      ),
      MenuButton(
        icon: Icons.psychology_outlined,
        label: 'Học tập theo\nnhóm năng lực',
        verticalPadding: 60,
        expand: true,
        onPressed: () => _openCategories(context), // TODO: TO CHANGE!!
      ),
    ];

    return Scaffold(
      appBar: CustomAppBar(title: 'Học tập', hideSettings: true),
      body: SafeArea(
        child: Column(
          children: <Widget>[

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: Column(children: buttons)
              ),
            ),

          ],
        ),
      ),
    );
  }
}

// @Preview()
// Widget preview() {
//   return LessonOrCategoryScreen();
// }