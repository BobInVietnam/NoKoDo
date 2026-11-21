import "package:flutter/material.dart";
import "package:nodyslexia/modules/settings/settings_screen.dart";
import "package:nodyslexia/utils/tts_service.dart";
import "package:provider/provider.dart";

import "../modules/settings/settings_viewmodel.dart";
import "../modules/settings/text_settings.dart";

class SettingButton extends StatelessWidget {
  final bool syncEnabled;
  final Function(BuildContext context)? onSettingsToggled;
  const SettingButton({super.key, this.syncEnabled = true, this.onSettingsToggled});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed:
          () {
            if (onSettingsToggled != null) {
              onSettingsToggled!(context);
            } else {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => ChangeNotifierProvider(
                    create:
                        (context) => SettingsViewModel(
                      settings: context.read<NokodoSettings>(),
                      ttsService: context.read<TtsService>(),
                    ),
                    child: SettingsScreen(syncEnabled: syncEnabled),
                  ),
                ),
              );
            }
          },
      style: ElevatedButton.styleFrom(
        shape: const CircleBorder(),
        padding: const EdgeInsets.all(12),
        backgroundColor: Colors.grey[300],
        foregroundColor: Colors.black54,
      ),
      child: const Icon(Icons.text_fields, size: 36),
    );
  }
}
