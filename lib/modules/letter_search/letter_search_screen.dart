import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/modules/letter_search/letter_search_viewmodel.dart';
import 'package:provider/provider.dart';

class LetterSearchScreen extends StatefulWidget {
  const LetterSearchScreen({super.key});

  @override
  State<LetterSearchScreen> createState() => _LetterSearchScreenState();
}

class _LetterSearchScreenState extends State<LetterSearchScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hintController;
  late final Animation<Color?> _hintColor;
  late final LetterSearchViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _hintController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    // Starts from the same color at alpha 0 so the fade doesn't pass through dark tints
    _hintColor = ColorTween(
      begin: const Color.fromARGB(0, 250, 250, 200),
      end: const Color.fromARGB(255, 250, 250, 180),
    ).animate(_hintController);

    _viewModel = context.read<LetterSearchViewModel>();
    _viewModel.addListener(_resetHintOnNewRound);
  }

  void _resetHintOnNewRound() {
    if (_viewModel.hintRequested == 0  && _hintController.value != 0) {
      _hintController.value = 0;
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_resetHintOnNewRound);
    _hintController.dispose();
    super.dispose();
  }

  Future<bool> _showExitConfirmation(BuildContext context) async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) {
            return AlertDialog(
              title: const Text('Thoát luyện tập?'),
              content: const Text(
                'Bài luyện tập đang diễn ra. Tiến trình hiện tại sẽ không được lưu. Bạn có chắc muốn thoát?',
              ),
              actions: <Widget>[
                TextButton(
                  child: const Text('Ở lại'),
                  onPressed: () {
                    Navigator.of(dialogContext).pop(false);
                  },
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  child: const Text('Thoát'),
                  onPressed: () {
                    Navigator.of(dialogContext).pop(true);
                  },
                ),
              ],
            );
          },
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<LetterSearchViewModel>();
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: viewModel.currentState != GameState.IN_PROGRESS,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          viewModel.closeTrial();
          viewModel.syncLessonResultIfCompleted();
          return;
        }
        final shouldPop = await _showExitConfirmation(context);
        if (shouldPop && context.mounted) {
          viewModel.syncLessonResultIfCompleted();
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: CustomAppBar(title: 'Tìm chữ cái',
          onReturn: (context) async {
            final canDirectPop =
                viewModel.currentState != GameState.IN_PROGRESS &&
                viewModel.currentState != GameState.COUNTDOWN;
            if (canDirectPop) {
              Navigator.pop(context);
            } else {
              final shouldPop = await _showExitConfirmation(
                context,
              );
              if (shouldPop && context.mounted) {
                Navigator.pop(context);
              }
            }
          },
        ),
        backgroundColor: Colors.teal.shade50,
        body: SafeArea(
          child: Column(
            children: [
              // Top Status Header / Timer Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 12.0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tìm chữ: Vòng ${viewModel.currentRound + 1}/${viewModel.totalRound}',
                      style: textTheme.displayMedium,
                    ),
                    viewModel.currentState == GameState.IN_PROGRESS
                        ? ElevatedButton.icon(
                      onPressed:
                      viewModel.hintRequested == 2
                          ? null
                          : () {
                        viewModel.requestHint();
                        if (viewModel.hintRequested == 1) {
                          _hintController.forward(from: 0);
                        }
                      },
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text("Gợi ý"),
                    )
                        : Container(),
                    if (viewModel.currentState == GameState.IN_PROGRESS)
                      Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            color: Colors.teal,
                            size: 20,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${viewModel.elapsedSeconds.toStringAsFixed(1)} giây',
                            style: textTheme.displayMedium,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Main body area depending on GameState
              Expanded(child: _buildBody(context, viewModel)),

            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, LetterSearchViewModel viewModel) {
    final textTheme = Theme.of(context).textTheme;

    switch (viewModel.currentState) {
      case GameState.START:
        return Center(
          child: ElevatedButton(
            onPressed: viewModel.startGame,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
            ),
            child: Text(
              'Bắt đầu trò chơi',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        );

      case GameState.COUNTDOWN:
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Chuẩn bị!',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: Colors.teal[800],
                ),
              ),
              const SizedBox(height: 20),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder:
                    (child, animation) =>
                        ScaleTransition(scale: animation, child: child),
                child: Text(
                  '${viewModel.countdownSeconds}',
                  key: ValueKey<int>(viewModel.countdownSeconds),
                  style: GoogleFonts.rowdies(
                    fontSize: 120,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal[700],
                  ),
                ),
              ),
            ],
          ),
        );

      case GameState.IN_PROGRESS:
        final feedback = viewModel.feedbackMessage;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 20),
            // Grid Display
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Container(
                  width: 1200,
                  height: 440,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.teal.withValues(alpha: 0.1),
                        spreadRadius: 2,
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(12.0),
                  alignment: Alignment.center,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final spacing = viewModel.currentSpacing;
                      final columns = viewModel.currentGridWidth;
                      final rows = viewModel.currentGridHeight;
                      final availableCellSize = math.min(
                        constraints.maxWidth / columns - 2 * spacing,
                        constraints.maxHeight / rows - 2 * spacing,
                      );
                      final cellSize = math.min(
                        viewModel.currentSize,
                        math.max(1.0, availableCellSize),
                      );
                      final grid = AnimatedBuilder(
                        animation: _hintController,
                        builder:
                            (context, _) => Column(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(viewModel.currentGridHeight, (
                                rowIndex,
                              ) {
                                return Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(
                                    viewModel.currentGridWidth,
                                    (colIndex) {
                                      final char =
                                          viewModel.displayGrid[rowIndex][colIndex];

                                      return Padding(
                                        padding: EdgeInsets.all(
                                          viewModel.currentSpacing,
                                        ),
                                        child: SizedBox(
                                          width: cellSize,
                                          height: cellSize,
                                          child: Material(
                                            color:
                                                viewModel.isInHintArea(
                                                      rowIndex,
                                                      colIndex,
                                                    )
                                                    ? (_hintColor.value ??
                                                        Colors.transparent)
                                                    : Colors.transparent,
                                            borderRadius: BorderRadius.circular(4.0),
                                            child: InkWell(
                                              borderRadius: BorderRadius.circular(
                                                4.0,
                                              ),
                                              onTapDown:
                                                  (details) =>
                                                      viewModel.handleCellTap(
                                                        rowIndex,
                                                        colIndex,
                                                        details.globalPosition.dx,
                                                        details.globalPosition.dy,
                                                      ),
                                              child: Center(
                                                child: Text(
                                                  char,
                                                  style: textTheme.bodyLarge
                                                      ?.copyWith(
                                                        fontSize: cellSize,
                                                        height: 1.0,
                                                        color: viewModel.isTargetHint(rowIndex, colIndex)
                                                            ? Colors.red.shade800 : Colors.black87,
                                                        fontWeight: viewModel.isTargetHint(rowIndex, colIndex)
                                                            ? FontWeight.bold : FontWeight.normal
                                                      ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                );
                              }),
                            ),
                      );
                      if (availableCellSize >= cellSize) return grid;

                      return SingleChildScrollView(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: grid,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          "Ký tự cần tìm: ${viewModel.target}",
                          style: textTheme.displayMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ReadContentButton(title: viewModel.target),
                    ],
                  ),
                  if (feedback != null)
                    AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color:
                        feedback == "Chính xác!"
                            ? Colors.green.shade100
                            : Colors.red.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    feedback,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color:
                          feedback == "Chính xác!"
                              ? Colors.green.shade800
                              : Colors.red.shade800,
                    ),
                  ),
                ),
                ],
              ),
            ),
          ],
        );

      case GameState.FINISHED:
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Chúc mừng! Bạn đã hoàn thành bài tập!',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal[800],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Kết quả chi tiết:',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.teal[900],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  itemCount: viewModel.results.length,
                  itemBuilder: (context, index) {
                    final res = viewModel.results[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.teal,
                          child: Text(
                            '${res["round"]}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          'Tìm chữ "${res["target"]}"',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          'Thời gian: ${(res["time"] as double).toStringAsFixed(1)} giây | Số lần bấm: ${res["attempts"]}',
                          style: GoogleFonts.poppins(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
    }
  }
}
