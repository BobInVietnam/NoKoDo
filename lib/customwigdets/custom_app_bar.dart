import 'package:flutter/material.dart';
import 'package:nodyslexia/customwigdets/call_support_button.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/customwigdets/return_button.dart';
import 'package:nodyslexia/customwigdets/settings_button.dart';

class CustomAppBar extends AppBar {
  CustomAppBar({
    super.key,
    required String title,
    void Function(BuildContext context)? onReturn,
    void Function(BuildContext context)? onSettingsToggled,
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
          ReadContentButton(title: title),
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
        onSettingsToggled: onSettingsToggled
      ),
      const SizedBox(width: 8)
    ],
    toolbarHeight: 80
  );
}