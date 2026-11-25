import "package:flutter/material.dart";
import "package:nodyslexia/data/repository_manager.dart";
import "package:nodyslexia/utils/tts_service.dart";
import "package:provider/provider.dart";

class CallSupportButton extends StatelessWidget {
  // 1. Make the callback optional and final for stateless immutability
  final void Function(BuildContext context)? onCallSupport;
  final Color backgroundColor;

  const CallSupportButton({super.key, this.onCallSupport, this.backgroundColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
        onPressed: () {
          if (onCallSupport != null) {
            onCallSupport!(context);
          } else {
            final tts = context.read<TtsService>();
            final trialLogger = context.read<RepoManager>().trialLogger;
            const options = [
              'Con không đọc được từ này',
              'Con bị hoa mắt',
              'Đọc lại giúp con',
            ];

            showDialog(
              context: context,
              builder: (dialogContext) => AlertDialog(
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final option in options)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6.0),
                        child: ElevatedButton.icon(
                           style: ElevatedButton.styleFrom(
                              foregroundColor: Colors.black,
                              backgroundColor: backgroundColor,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: Colors.teal, width: 6),
                              ),
                              elevation: 3,
                            ),
                          icon: const Icon(Icons.volume_up, size: 36),
                          label: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12.0),
                            child: Text(
                              option,
                              style: Theme.of(dialogContext).textTheme.displayMedium,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          onPressed: () {
                            trialLogger.logEvent(
                              eventType: 'SUPPORT_CALLED',
                              eventCode: 'support',
                              payload: {'prompt': option},
                            );
                            tts.speak(option);
                          },
                        ),
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Đóng', style: TextStyle(color: Colors.black87)),
                  ),
                ],
              ),
            ).then((_) => tts.stop()); // stop any speech still playing when the dialog closes
          }
        },
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.all(12),
        backgroundColor: Colors.grey[300],
        foregroundColor: Colors.black54,
        elevation: 2, // Minor shadow adjustment matching ReadingScreen layouts
      ),
      icon: Icon(Icons.back_hand_sharp, size: 36),
      label: Text(
        "Cần giúp",
        style: Theme.of(context).textTheme.displayMedium
      ),
    );
  }
}