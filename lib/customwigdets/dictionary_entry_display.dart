import 'dart:io';
import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:nodyslexia/models/dictionary_entry.dart';
import 'package:nodyslexia/utils/tts_service.dart';

class DictionaryDetailDialog extends StatelessWidget {
  // 1. Made the dictionary entry item nullable
  final DictionaryEntry? wordItem;
  final TtsService ttsService;

  const DictionaryDetailDialog({
    super.key,
    this.wordItem,
    required this.ttsService,
  });

  /// Static helper method to cleanly present this dialog from any screen context
  static void show(
    BuildContext context,
    DictionaryEntry? item,
    TtsService tts,
  ) {
    showDialog(
      context: context,
      builder:
          (context) => DictionaryDetailDialog(wordItem: item, ttsService: tts),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isWordNull = wordItem == null;

    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.0)),
      contentPadding: const EdgeInsets.all(
        24.0,
      ), // Slightly expanded padding for the error layout look
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isWordNull) ...[
            // --- FALLBACK STATE: Word not found layout ---
            const SizedBox(height: 10),
            Icon(
              Icons
                  .sentiment_dissatisfied_outlined, // Clean, native sad face icon
              size: 72,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'Không tìm thấy từ trong thư viện',
              style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
          ] else ...[
            // --- STANDARD STATE: Valid Dictionary Entry Layout ---

            // 1. Dynamic Image Frame Loader from Internal App Storage
            FutureBuilder<Directory>(
              future: getApplicationDocumentsDirectory(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return Container(
                    height: 160,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12.0),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.teal),
                    ),
                  );
                }

                final String imagePath = p.join(
                  snapshot.data!.path,
                  wordItem!.imageName,
                );
                final File imageFile = File(imagePath);

                return Container(
                  constraints: const BoxConstraints(maxHeight: 400),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    borderRadius: BorderRadius.circular(12.0),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12.0),
                    child:
                        imageFile.existsSync()
                            ? Image.file(
                              imageFile,
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.center,
                            )
                            : const Icon(
                              Icons.menu_book_rounded,
                              size: 60,
                              color: Colors.teal,
                            ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // 2. Word Header Token display
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  wordItem!.word,
                  style: textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.teal.shade800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(width: 12),
                ReadContentButton(title: wordItem!.word)
              ],
            ),
            const SizedBox(height: 10),

            if (wordItem!.pronunciation.trim().isNotEmpty) ...[
              Text(
                'Phát âm: ${wordItem!.pronunciation}',
                style: textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    wordItem!.description,
                    style: textTheme.bodyLarge!.copyWith(
                      color: Colors.black,
                      height: 1.5,
                    ),
                    textAlign: TextAlign.justify,
                  ),
                ),
                const SizedBox(width: 8),
                ReadContentButton(title: wordItem!.description),
              ],
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (!isWordNull) {
              ttsService
                  .stop(); // Only attempt stop if TTS was possibly triggered
            }
            Navigator.pop(context);
          },
          child: Text('Đóng'),
        ),
      ],
    );
  }
}
