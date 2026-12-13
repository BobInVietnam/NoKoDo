import 'package:flutter/material.dart';

/// Gives the active field more room while the software keyboard is visible.
class KeyboardExpandingField extends StatefulWidget {
  const KeyboardExpandingField({
    super.key,
    required this.child,
    required this.reservedHeight,
  });

  final TextField child;

  /// Space above the keyboard reserved for surrounding content and actions.
  final double reservedHeight;

  @override
  State<KeyboardExpandingField> createState() => _KeyboardExpandingFieldState();
}

class _KeyboardExpandingFieldState extends State<KeyboardExpandingField>
    with WidgetsBindingObserver {
  bool _hasFocus = false;

  void _onFocusChange(bool hasFocus) {
    if (_hasFocus == hasFocus) return;
    setState(() => _hasFocus = hasFocus);
    if (hasFocus) {
      WidgetsBinding.instance.addObserver(this);
    } else {
      WidgetsBinding.instance.removeObserver(this);
    }
  }

  @override
  void didChangeMetrics() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold can consume the keyboard inset before it reaches the field.
    final viewport = MediaQueryData.fromView(View.of(context));
    final height = viewport.size.height -
        viewport.viewInsets.bottom -
        viewport.padding.vertical -
        widget.reservedHeight;
    final shouldExpand =
        _hasFocus && viewport.viewInsets.bottom > 0 && height > 64;

    return Focus(
      canRequestFocus: false,
      onFocusChange: _onFocusChange,
      child: SizedBox(
        height: shouldExpand ? height : null,
        child: widget.child,
      ),
    );
  }
}
