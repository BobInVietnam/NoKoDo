// item_grid_screen.dart
import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/unit.dart';
import 'package:nodyslexia/modules/practice/unit/unit_selection_viewmodel.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_screen.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:nodyslexia/utils/audio_recorder.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:provider/provider.dart';

class UnitSelectionScreen extends StatefulWidget {
  const UnitSelectionScreen({super.key});

  @override
  State<UnitSelectionScreen> createState() => _UnitSelectionScreenState();
}

class _UnitSelectionScreenState extends State<UnitSelectionScreen> {
  bool _openingUnit = false;

  Future<void> _navigateToPractice(Unit unit) async {
    if (_openingUnit) return;
    setState(() => _openingUnit = true);

    try {
      final settings = context.read<NokodoSettings>();
      final repoManager = context.read<RepoManager>();
      final customSettings = await repoManager.getCustomSettings(unit.id);
      debugPrint(customSettings.toString());
      await settings.updateFromMap(customSettings);
      final initialSettings = settings.toMap();

      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => ChangeNotifierProvider(
            create: (innerContext) => WeekPracticeViewModel(
              unitId: unit.id,
              initialSettings: initialSettings,
              repoManager: innerContext.read<RepoManager>(),
              ttsService: innerContext.read<TtsService>(),
              localDatabase: innerContext.read<LocalDatabase>(),
              audioRecorder: innerContext.read<AudioRecorder>(),
            ),
            child: const WeekPracticeScreen(),
          ),
        ),
      );
    } catch (error) {
      debugPrint('Failed to open week practice: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể tải bài tập. Vui lòng thử lại.')),
      );
    } finally {
      if (mounted) {
        setState(() => _openingUnit = false);
      }
    }
  }

  Widget _buildUnitCard(BuildContext context, int index) {
    final viewModel = context.watch<UnitSelectionViewModel>();
    final textTheme = Theme.of(context).textTheme;

    final isEven = index % 2 == 0;
    final backgroundColor = isEven ? Colors.white : Colors.teal.shade50;

    return ElevatedButton(
      onPressed: _openingUnit
          ? null
          : () => _navigateToPractice(viewModel.units[index]),
      style: ElevatedButton.styleFrom(
        elevation: 3.0,
        backgroundColor: backgroundColor,
        foregroundColor: Colors.black,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.0),
          side: const BorderSide(color: Colors.teal, width: 6),
        ),
      ),
      child: Center(
        child: Text(
          viewModel.units[index].name,
          style: textTheme.displayMedium,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<UnitSelectionViewModel>();
    final message = viewModel.syncMessage;
    if (message != null) {
      viewModel.syncMessage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      });
    }
    return  Scaffold(
      appBar: CustomAppBar(title: "Danh sách bài tập tuần"),
        body: SafeArea(
          child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
                  Expanded(
                    child: viewModel.loading
                        ? const Center(child: CircularProgressIndicator())
                        : GridView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 16.0,
                        mainAxisSpacing: 16.0,
                        childAspectRatio: 2.5,
                      ),
                      itemCount: viewModel.units.length,
                      itemBuilder: (context, index) => _buildUnitCard(context, index)
                    ),
                  ),
                  const SizedBox(height: 16), // Spacer before bottom bar
                ],
            )
          ),
        );
  }
}