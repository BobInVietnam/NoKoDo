import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_sound/flutter_sound.dart';

Future<void> playAnswerSound(bool isCorrect) async {
  final asset = isCorrect ? 'correct.mp3' : 'incorrect.mp3';
  try {
    final data = await rootBundle.load('assets/sfx/$asset');
    final player = FlutterSoundPlayer();
    try {
      await player.openPlayer();
      final finished = Completer<void>();
      await player.startPlayer(
        fromDataBuffer: data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        ),
        codec: Codec.mp3,
        whenFinished: () => finished.complete(),
      );
      await finished.future.timeout(const Duration(seconds: 10));
    } finally {
      await player.closePlayer();
    }
  } catch (error) {
    debugPrint('Answer sound playback failed ($asset): $error');
  }
}
