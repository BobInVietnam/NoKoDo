import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/call_support_button.dart';
import 'package:nodyslexia/customwigdets/return_button.dart';
import 'package:nodyslexia/customwigdets/settings_button.dart';
import 'package:nodyslexia/utils/tts_service.dart';
import 'package:provider/provider.dart';

class CustomAppBar extends AppBar {
  CustomAppBar({
    super.key,
    required String title,
    void Function(BuildContext context)? onReturn,
    bool syncEnabled = true,
    bool hideSettings = false,
  }) : super(
    leading: ReturnButton(
      onReturn: onReturn,
    ),
    title: Builder(
      builder: (context) => Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.displayLarge,
          ),
          const SizedBox(width: 8),
          ElevatedButton(
              style: ElevatedButton.styleFrom(
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(12),
                backgroundColor: Colors.grey[300],
                foregroundColor: Colors.black54,
                elevation: 2, // Minor shadow adjustment matching ReadingScreen layouts
              ),
            onPressed: () => context.read<TtsService>().speak(title),
            child: const Icon(Icons.volume_up, size: 36),
          ),
        ],
      ),
    ),
    centerTitle: true,
    backgroundColor: Colors.teal.shade800,
    foregroundColor: Colors.white,
    actions: [
      CallSupportButton(),
      const SizedBox(width: 8),
      hideSettings? const SizedBox() : SettingButton(
        syncEnabled: syncEnabled,
      ),
      const SizedBox(width: 8)
    ],
    toolbarHeight: 80
  );
}