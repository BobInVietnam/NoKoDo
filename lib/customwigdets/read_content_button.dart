import 'package:flutter/material.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:provider/provider.dart';

class ReadContentButton extends StatelessWidget {
  final String title;
  const ReadContentButton({super.key,
    required this.title});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        shape: const CircleBorder(),
        padding: const EdgeInsets.all(12),
        backgroundColor: Colors.grey[300],
        foregroundColor: Colors.black54,
        elevation: 2, // Minor shadow adjustment matching ReadingScreen layouts
      ),
      onPressed: () {
        if (title.isEmpty) return;
        final tts = context.read<TtsService>();
        final trialLogger = context.read<RepoManager>().trialLogger;
        trialLogger.logEvent(
          eventType: 'TTS_START',
          eventCode: 'ttsstart',
          payload: {'content': title},
        );
        tts.speak(
          title,
          onComplete: () {
            trialLogger.logEvent(
              eventType: 'TTS_STOP',
              eventCode: 'ttsstop',
              payload: {},
            );
          },
        );
      },
      child: const Icon(Icons.volume_up, size: 36),
    );
  }
}