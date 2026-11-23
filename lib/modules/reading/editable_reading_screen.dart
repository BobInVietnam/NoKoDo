// screens/editable_reading_screen.dart
import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/dictionary_entry_display.dart';
import 'package:provider/provider.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/custom_app_bar.dart';
import 'package:nodyslexia/utils/tts_service.dart';

// Import your ViewModel
import 'package:nodyslexia/modules/reading/editable_reading_viewmodel.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';

import '../../data/persistence.dart';

import '../../models/converted_file.dart';
import '../editing/editing_screen.dart';
import '../editing/editing_viewmodel.dart';

class EditableReadingScreen extends StatelessWidget {
  // Use a local key reference inside the context hierarchy to calculate placement targets
  final GlobalKey _textKey = GlobalKey();

  EditableReadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<EditableReadingViewModel>();

    final settings = context.watch<NokodoSettings>();
    final selection = viewModel.currentSelection?.trim();
    final hasSelection = selection != null && selection.isNotEmpty;
    final isHighlighted = settings.highlights.contains(selection);
    final canRead = viewModel.paragraphs.isNotEmpty;
    final isRecording = viewModel.audioRecorder.isRecording;
    final activeTtsMode = viewModel.ttsState == TtsState.playing
        ? viewModel.currentTtsMode
        : TtsMode.none;

    Future<void> explainSelection() async {
      final entry = await viewModel.getWordDefinition();
      if (context.mounted) {
        DictionaryDetailDialog.show(context, entry, viewModel.ttsService);
      }
    }

    Future<void> toggleHighlight() async {
      final text = viewModel.currentSelection?.trim();
      if (text == null || text.isEmpty) return;
      final db = context.read<LocalDatabase>();
      final highlighted = settings.highlights.contains(text);
      if (highlighted) {
        await settings.removeHighlight(db, text);
      } else {
        await settings.addHighlight(db, text);
      }
      viewModel.repoManager.trialLogger.logEvent(
        eventType: highlighted ? 'UNHIGHLIGHT_TEXT' : 'HIGHLIGHT_TEXT',
        eventCode: highlighted ? 'unhighlight' : 'highlight',
        payload: {'content': text},
      );
    }

    Future<void> editText() async {
      if (viewModel.ttsState == TtsState.playing) {
        viewModel.handleStopReading();
      }
      final newFile = await Navigator.push<ConvertedFile>(
        context,
        MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider(
            create: (providerContext) => EditingViewModel(
              file: viewModel.file,
              localDatabase: providerContext.read<LocalDatabase>(),
            ),
            child: const EditingScreen(),
          ),
        ),
      );
      if (context.mounted && newFile != null) viewModel.refreshContent(newFile);
    }
    if (viewModel.isMessageUpdated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !viewModel.isMessageUpdated) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(viewModel.toggleSnackbarMessage())),
        );
      });
    }

    return Scaffold(
      appBar: CustomAppBar(
        title: 'Đọc văn bản',
        syncEnabled: false,
        onReturn: (context) {
          Navigator.pop(context, viewModel.file);
          viewModel.repoManager.sendHighlightList();
        },
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            // Text Display Area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: GestureDetector(
                  // onTap: viewModel.removeSelectionMenu,
                  child: Container(
                    padding: const EdgeInsets.all(12.0),
                    decoration: BoxDecoration(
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
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: List.generate(viewModel.paragraphs.length, (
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
                                          key: isSelected ? _textKey : null,
                                          paragraphText,
                                          isSelected
                                              ? viewModel.currentWordStart
                                              : -1,
                                          isSelected
                                              ? viewModel.currentWordEnd
                                              : -1,
                                          textAlign: TextAlign.justify,
                                          onTextSelected: (selection, offset) {
                                            if (isSelected) {
                                              viewModel.updateSelection(
                                                selection,
                                                offset,
                                              );
                                            }
                                          },
                                          onReadPressed: () {
                                            viewModel.toggleTtsSelection();
                                          },
                                          onDefinePressed: explainSelection,
                                          onHighlightPressed: toggleHighlight,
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
                      ),
                    ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  _readButton('Đọc toàn bộ', Icons.volume_up, TtsMode.all,
                      canRead ? viewModel.toggleTtsAll : null, activeTtsMode),
                  _readButton('Đọc đoạn đã chọn', Icons.volume_down, TtsMode.paragraph,
                      canRead ? viewModel.toggleTtsParagraph : null, activeTtsMode),
                  _readButton('Đọc phần đã chọn', Icons.record_voice_over, TtsMode.selection,
                      hasSelection ? viewModel.toggleTtsSelection : null, activeTtsMode),
                  _button(
                    isRecording ? 'Dừng ghi âm' : 'Ghi âm',
                    isRecording ? Icons.stop_circle : Icons.mic,
                    viewModel.isUploadingAudio ? null : viewModel.toggleRecording,
                    active: isRecording,
                  ),
                  _button(
                    viewModel.areParagraphsMerged ? 'Tách đoạn' : 'Gộp đoạn',
                    viewModel.areParagraphsMerged ? Icons.view_agenda : Icons.subject,
                    canRead ? viewModel.toggleParagraphLayout : null,
                  ),
                  TextFieldTapRegion(
                    child: _button(
                      isHighlighted ? 'Bỏ tô sáng' : 'Tô sáng',
                      isHighlighted ? Icons.format_clear : Icons.draw,
                      hasSelection ? toggleHighlight : null,
                    ),
                  ),
                  TextFieldTapRegion(
                    child: _button(
                      'Giải nghĩa',
                      Icons.menu_book_outlined,
                      hasSelection ? explainSelection : null,
                    ),
                  ),
                  _button('Chỉnh sửa', Icons.edit_outlined, editText),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readButton(
    String label,
    IconData icon,
    TtsMode mode,
    VoidCallback? onPressed,
    TtsMode activeMode,
  ) {
    final active = mode == activeMode;
    return TextFieldTapRegion(
      child: _button(
        active ? 'Dừng đọc' : label,
        active ? Icons.stop_circle : icon,
        onPressed,
        active: active,
      ),
    );
  }

  Widget _button(
    String label,
    IconData icon,
    VoidCallback? onPressed, {
    bool active = false,
  }) {
    return Tooltip(
      message: label,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          shape: const CircleBorder(),
          padding: const EdgeInsets.all(12),
          backgroundColor: active ? Colors.red : Colors.grey[300],
          foregroundColor: active ? Colors.white : Colors.black54,
          elevation: 2,
        ),
        onPressed: onPressed,
        child: Icon(icon, size: 36, semanticLabel: label),
      ),
    );
  }
}
