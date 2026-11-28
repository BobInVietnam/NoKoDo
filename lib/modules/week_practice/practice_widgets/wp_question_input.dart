import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_sound/flutter_sound.dart';
import 'package:nodyslexia/customwigdets/adjustable_text.dart';
import 'package:nodyslexia/customwigdets/read_content_button.dart';
import 'package:nodyslexia/models/lesson_question.dart';
import 'package:nodyslexia/modules/settings/text_settings.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';
import 'package:nodyslexia/modules/week_practice/week_practice_viewmodel.dart';
import 'package:provider/provider.dart';

/// Input widget for the question's type + check button + result banner.
/// Give it a key that changes per question so the input state resets.
class QuestionInputSection extends StatelessWidget {
  final LessonQuestion question;

  final int questionIndex;
  final ValueChanged<String?> onTextSelected;

  const QuestionInputSection({
    super.key,
    required this.question,
    required this.questionIndex,
    required this.onTextSelected,
  });

  static Future<void> _playAnswerSound(bool isCorrect) async {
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
      debugPrint('Week Practice sound playback failed ($asset): $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<WeekPracticeLessonViewModel>();
    final answers = viewModel.answerList;
    if (questionIndex >= answers.length) return const SizedBox.shrink();
    final (:status, :draft) = answers[questionIndex];
    final locked = questionIndex != viewModel.currentQuestionIndex ||
        status == WeekPracticeLessonViewModel.correct;

    void saveDraft(List<String> draft) {
      if (identical(answers, viewModel.answerList)) {
        viewModel.saveAnswerDraft(questionIndex, draft);
      }
    }

    bool? submit(List<String> inputs) {
      if (!identical(answers, viewModel.answerList) ||
          questionIndex != viewModel.currentQuestionIndex ||
          answers[questionIndex].status == WeekPracticeLessonViewModel.correct) {
        return null;
      }
      viewModel.submitAnswer(inputs);
      final isCorrect = viewModel.answerList[questionIndex].status ==
          WeekPracticeLessonViewModel.correct;
      unawaited(_playAnswerSound(isCorrect));
      if (isCorrect && context.mounted) {
        final gifNumber = Random().nextInt(3) + 1;
        unawaited(
          showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Image.asset(
                  'assets/gifs/agree$gifNumber.gif',
                  width: 280,
                  height: 280,
                  fit: BoxFit.contain,
                  semanticLabel: 'Chính xác!',
                ),
              ),
            ),
          ),
        );
      }
      return isCorrect;
    }

    final Widget input = switch (question.type) {
      0 => _TextInput(
        question: question,
        locked: locked,
        draft: draft,
        onDraftChanged: saveDraft,
        onSubmit: submit,
      ),
      1 => _MultipleChoiceInput(
        onTextSelected: onTextSelected,
        question: question,
        choiceOrder: viewModel.choiceOrderFor(questionIndex),
        locked: locked,
        draft: draft,
        onDraftChanged: saveDraft,
        onSubmit: submit,
      ),
      2 => _OrderInput(
        onTextSelected: onTextSelected,
        question: question,
        locked: locked,
        draft: draft,
        onDraftChanged: saveDraft,
        onSubmit: submit,
      ),
      3 => _MatchInput(
        onTextSelected: onTextSelected,
        question: question,
        locked: locked,
        draft: draft,
        onDraftChanged: saveDraft,
        onSubmit: submit,
      ),
      4 => _PassageSelectionInput(
        locked: locked,
        draft: draft,
        onDraftChanged: saveDraft,
        onSubmit: submit,
      ),
      5 => _ConfirmInput(locked: locked, onSubmit: submit),
      _ => const _PlaceholderInput(),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        input,
        const SizedBox(height: 12),
        _StatusBanner(status: status),
      ],
    );
  }
}

// ───────────────────────────── Type 0: text ─────────────────────────────

class _TextInput extends StatefulWidget {
  final LessonQuestion question;
  final bool locked;
  final ValueChanged<List<String>> onSubmit;

  final List<String> draft;
  final ValueChanged<List<String>> onDraftChanged;

  const _TextInput({
    required this.question,
    required this.locked,
    required this.draft,
    required this.onDraftChanged,
    required this.onSubmit,
  });

  @override
  State<_TextInput> createState() => _TextInputState();
}

class _TextInputState extends State<_TextInput> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.draft.firstOrNull);
    _controller.addListener(_onChanged);
  }

  void _onChanged() {
    widget.onDraftChanged([_controller.text]);
    setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.locked || _controller.text.trim().isEmpty) return;
    widget.onSubmit([_controller.text]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          enabled: !widget.locked,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(
            hintText: 'Nhập câu trả lời...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        _CheckButton(
          enabled: !widget.locked && _controller.text.trim().isNotEmpty,
          onPressed: _submit,
        ),
      ],
    );
  }
}

// ───────────────────────────── Type 1: multiple choice ─────────────────────────────

class _MultipleChoiceInput extends StatefulWidget {
  final LessonQuestion question;
  final ValueChanged<String?> onTextSelected;
  final List<int> choiceOrder;
  final bool locked;
  final bool? Function(List<String>) onSubmit;

  final List<String> draft;
  final ValueChanged<List<String>> onDraftChanged;

  const _MultipleChoiceInput({
    required this.onTextSelected,
    required this.question,
    required this.choiceOrder,
    required this.locked,
    required this.draft,
    required this.onDraftChanged,
    required this.onSubmit,
  });

  @override
  State<_MultipleChoiceInput> createState() => _MultipleChoiceInputState();
}

class _MultipleChoiceInputState extends State<_MultipleChoiceInput> {
  late final Set<int> _selected = widget.draft.map(int.parse).toSet();
  Timer? _correctHighlightTimer;
  bool _showCorrectChoices = false;

  @override
  void didUpdateWidget(covariant _MultipleChoiceInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locked || widget.question != oldWidget.question) {
      _correctHighlightTimer?.cancel();
      _showCorrectChoices = false;
    }
  }

  @override
  void dispose() {
    _correctHighlightTimer?.cancel();
    super.dispose();
  }

  void _submit(List<String> choices) {
    final result = widget.onSubmit(_selected.map((i) => choices[i]).toList());
    if (result != false) return;

    _correctHighlightTimer?.cancel();
    setState(() => _showCorrectChoices = true);
    _correctHighlightTimer = Timer(const Duration(seconds: 1), () {
      setState(() => _showCorrectChoices = false);
    });
  }

  // More than one correct answer -> checkboxes, otherwise single choice
  bool get _isMulti => (widget.question.answer?.length ?? 0) > 1;

  void _toggle(int index) {
    setState(() {
      if (_isMulti) {
        if (!_selected.remove(index)) _selected.add(index);
      } else {
        _selected
          ..clear()
          ..add(index);
      }
    });
    widget.onDraftChanged(_selected.map((index) => '$index').toList());
  }

  @override
  Widget build(BuildContext context) {
    final choices = widget.question.choices ?? const <String>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        for (final i in widget.choiceOrder)
          _ChoiceTile(
            text: choices[i],
            onTextSelected: widget.onTextSelected,
            highlighted: _selected.contains(i),
            showCorrectHighlight: _showCorrectChoices &&
                (widget.question.answer?.contains(choices[i]) ?? false),
            leading: Icon(
              _isMulti
                  ? (_selected.contains(i) ? Icons.check_box : Icons.check_box_outline_blank)
                  : (_selected.contains(i)
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked),
              color: Colors.teal,
              size: 32,
            ),
            onTap: widget.locked ? null : () => _toggle(i),
          ),
        _CheckButton(
          enabled: !widget.locked && _selected.isNotEmpty,
          onPressed: () => _submit(choices),
        ),
      ],
    );
  }
}

// ───────────────────────────── Type 2: sort ─────────────────────────────

class _OrderInput extends StatefulWidget {
  final LessonQuestion question;
  final ValueChanged<String?> onTextSelected;
  final bool locked;
  final ValueChanged<List<String>> onSubmit;

  final List<String> draft;
  final ValueChanged<List<String>> onDraftChanged;

  const _OrderInput({
    required this.onTextSelected,
    required this.question,
    required this.locked,
    required this.draft,
    required this.onDraftChanged,
    required this.onSubmit,
  });

  @override
  State<_OrderInput> createState() => _OrderInputState();
}

class _OrderInputState extends State<_OrderInput> {
  late List<String> _order;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _order = widget.draft.isEmpty
        ? _shuffled(widget.question.answer ?? const <String>[])
        : List.of(widget.draft);
  }

  /// Random order that is never already the correct one.
  static List<String> _shuffled(List<String> original) {
    final list = [...original];
    if (original.toSet().length < 2) return list;
    final random = Random();
    do {
      list.shuffle(random);
    } while (listEquals(list, original));
    return list;
  }

  void _onTap(int index) {
    setState(() {
      if (_selected == null) {
        _selected = index;
      } else if (_selected == index) {
        _selected = null;
      } else {
        final tmp = _order[_selected!];
        _order[_selected!] = _order[index];
        _order[index] = tmp;
        _selected = null;
      }
    });
    widget.onDraftChanged(_order);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < _order.length; i++)
          _ChoiceTile(
            text: _order[i],
            onTextSelected: widget.onTextSelected,
            highlighted: _selected == i,
            leading: _Badge(number: i + 1),
            onTap: widget.locked ? null : () => _onTap(i),
          ),
        _CheckButton(
          enabled: !widget.locked,
          onPressed: () {
            widget.onDraftChanged(_order);
            widget.onSubmit(List.of(_order));
          },
        ),
      ],
    );
  }
}

// ───────────────────────────── Type 3: pair matching ─────────────────────────────

class _MatchInput extends StatefulWidget {
  final LessonQuestion question;
  final ValueChanged<String?> onTextSelected;
  final bool locked;
  final ValueChanged<List<String>> onSubmit;

  final List<String> draft;
  final ValueChanged<List<String>> onDraftChanged;

  const _MatchInput({
    required this.onTextSelected,
    required this.question,
    required this.locked,
    required this.draft,
    required this.onDraftChanged,
    required this.onSubmit,
  });

  @override
  State<_MatchInput> createState() => _MatchInputState();
}

class _MatchInputState extends State<_MatchInput> {
  static final List<Color> _pairColors = [
    Colors.red.shade100,
    Colors.orange.shade100,
    Colors.yellow.shade100,
    Colors.green.shade100,
    Colors.blue.shade100,
    Colors.purple.shade100,
    Colors.pink.shade100,
    Colors.teal.shade100,
  ];

  late final List<String> _left;
  late final List<String> _right;
  late final List<int> _rightOrder; // display order of the right column (indexes into _right)
  late final List<int> _leftOrder;
  final Map<int, int> _matches = {}; // left index -> right index
  int? _selectedLeft;
  int? _selectedRight;

  @override
  void initState() {
    super.initState();
    final choices = widget.question.choices ?? const <String>[];
    final half = choices.length ~/ 2;
    _left = choices.sublist(0, half);
    _right = choices.sublist(half);
    final saved = widget.draft.map(int.parse).toList();
    final rowCount = _right.length;
    if (saved.isEmpty) {
      _rightOrder = _shuffledIndexes(rowCount);
      _leftOrder = List.generate(rowCount, (row) => row < half ? row : -1);
    } else {
      _rightOrder = saved.sublist(0, rowCount);
      _leftOrder = saved.sublist(rowCount, rowCount * 2);
      for (final leftIndex in saved.skip(rowCount * 2)) {
        _matches[leftIndex] = _rightOrder[_leftOrder.indexOf(leftIndex)];
      }
    }
  }

  /// Shuffled 0..n-1 that is never the identity order.
  static List<int> _shuffledIndexes(int n) {
    final list = List<int>.generate(n, (i) => i);
    if (n < 2) return list;
    bool isIdentity() => list.asMap().entries.every((e) => e.key == e.value);
    do {
      list.shuffle();
    } while (isIdentity());
    return list;
  }

  void _saveDraft() {
    widget.onDraftChanged([
      for (final index in _rightOrder) '$index',
      for (final index in _leftOrder) '$index',
      for (final index in _matches.keys) '$index',
    ]);
  }

  void _tapLeft(int l) {
    setState(() {
      _selectedLeft = _selectedLeft == l ? null : l;
      _tryMatch();
    });
  }

  void _tapRight(int r) {
    setState(() {
      _selectedRight = _selectedRight == r ? null : r;
      _tryMatch();
    });
  }

  void _tryMatch() {
    final l = _selectedLeft;
    final r = _selectedRight;
    if (l == null || r == null) return;
    final sourceRow = _leftOrder.indexOf(l);
    final targetRow = _rightOrder.indexOf(r);
    _leftOrder[sourceRow] = _leftOrder[targetRow];
    _leftOrder[targetRow] = l;
    _matches.removeWhere((key, value) => key == l || value == r);
    _matches[l] = r;
    _selectedLeft = null;
    _selectedRight = null;
    _saveDraft();
  }

  void _reset() {
    setState(() {
      _matches.clear();
      for (var row = 0; row < _leftOrder.length; row++) {
        _leftOrder[row] = row < _left.length ? row : -1;
      }
      _selectedLeft = null;
      _selectedRight = null;
    });
    _saveDraft();
  }

  Widget _buildMatchRow(int row) {
    final leftIndex = _leftOrder[row];
    final rightIndex = _rightOrder[row];
    final paired = _matches[leftIndex] == rightIndex;
    final color = paired ? _pairColors[leftIndex % _pairColors.length] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: leftIndex < 0
              ? const SizedBox.shrink()
              : _ChoiceTile(
                  text: _left[leftIndex],
                  onTextSelected: widget.onTextSelected,
                  highlighted: _selectedLeft == leftIndex,
                  leading: paired
                ? _Badge(number: leftIndex + 1, color: color)
                : null,
                  onTap: widget.locked ? null : () => _tapLeft(leftIndex),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _ChoiceTile(
            text: _right[rightIndex],
            onTextSelected: widget.onTextSelected,
            highlighted: _selectedRight == rightIndex,
            leading: paired
                      ? _Badge(number: leftIndex + 1, color: color)
                      : null,
            onTap: widget.locked ? null : () => _tapRight(rightIndex),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final allMatched = _left.isNotEmpty && _matches.length == _left.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var row = 0; row < _rightOrder.length; row++)
          _buildMatchRow(row),
        _ChoiceTile(
          text: 'Chọn lại',
          onTextSelected: widget.onTextSelected,
          leading: const Icon(Icons.refresh),
          onTap: widget.locked || _matches.isEmpty ? null : _reset,
        ),
        _CheckButton(
          enabled: !widget.locked && allMatched,
          onPressed: () => widget.onSubmit(
            List.generate(_left.length, (l) => _right[_matches[l]!]),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── Type 5: simple prompt ─────────────────────────────

class _ConfirmInput extends StatelessWidget {
  const _ConfirmInput({required this.locked, required this.onSubmit});

  final bool locked;
  final ValueChanged<List<String>> onSubmit;

  @override
  Widget build(BuildContext context) {
    return _CheckButton(
      enabled: !locked,
      onPressed: () => onSubmit(const []),
    );
  }
}

// ───────────────────────────── Type 4: passage selection ─────────────────────────────

class _PassageSelectionInput extends StatefulWidget {
  const _PassageSelectionInput({
    required this.locked,
    required this.draft,
    required this.onDraftChanged,
    required this.onSubmit,
  });

  final bool locked;
  final List<String> draft;
  final ValueChanged<List<String>> onDraftChanged;
  final ValueChanged<List<String>> onSubmit;

  @override
  State<_PassageSelectionInput> createState() => _PassageSelectionInputState();
}

class _PassageSelectionInputState extends State<_PassageSelectionInput> {
  late final List<String> _words = List.of(widget.draft);

  void _addWord(String word) {
    setState(() => _words.add(word));
    widget.onDraftChanged(_words);
  }

  void _removeWord(int index) {
    setState(() => _words.removeAt(index));
    widget.onDraftChanged(_words);
  }

  @override
  Widget build(BuildContext context) {
    final selection = context.select(
      (WeekPracticeViewModel viewModel) =>
        viewModel.questionSelection?.trim()
          ?? viewModel.currentSelection?.trim(),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < _words.length; index++)
          Row(
            children: [
              Expanded(
                child: Center(child: AdjustableText(_words[index]))
              ),
              ReadContentButton(title: _words[index]),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(12),
                  backgroundColor: Colors.grey[300],
                  foregroundColor: Colors.black54,
                  elevation: 2, // Minor shadow adjustment matching ReadingScreen layouts
                ),
                onPressed: widget.locked ? null : () => _removeWord(index),
                child: const Icon(Icons.delete_outline, size: 36),
              ),
            ],
          ),
        TextFieldTapRegion(
          child: ElevatedButton(
            onPressed: widget.locked || selection == null || selection.isEmpty
                ? null
                : () => _addWord(selection),
            child: const Text('Chọn'),
          ),
        ),
        _CheckButton(
          enabled: !widget.locked && _words.isNotEmpty,
          onPressed: () => widget.onSubmit(List.of(_words)),
        ),
      ],
    );
  }
}

class _PlaceholderInput extends StatelessWidget {
  const _PlaceholderInput();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Text(
          'Dạng câu hỏi này sẽ sớm được cập nhật.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}

// ───────────────────────────── Shared pieces ─────────────────────────────

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.text,
    required this.onTextSelected,
    this.highlighted = false,
    this.showCorrectHighlight = false,
    this.leading,
    this.onTap,
  });

  final String text;
  final ValueChanged<String?> onTextSelected;
  final bool highlighted;
  final bool showCorrectHighlight;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<NokodoSettings>();
    final backgroundColor = settings.backgroundColor;
    final tileColor = highlighted
        ? Color.alphaBlend(
            Colors.teal.withValues(alpha: 0.18),
            backgroundColor,
          )
        : backgroundColor;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Colors.teal, width: 4),
    );
    final label = SelectableText(
      text,
      textAlign: TextAlign.center,
      onTap: onTap,
      onSelectionChanged: (selection, _) {
        final selectedText = selection.isValid &&
                !selection.isCollapsed &&
                selection.end <= text.length
            ? selection.textInside(text)
            : null;
        onTextSelected(selectedText);
      },
      style: TextStyle(
        fontSize: settings.fontSize,
        color: settings.color.withAlpha((255 * settings.fontOpacity).toInt()),
        fontFamily: settings.fontFamily,
        letterSpacing: settings.letterSpacing,
        wordSpacing: settings.wordSpacing,
        fontWeight: settings.fontWeight,
      ),
    );
    final readButton = ReadContentButton(title: text);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        elevation: 3,
        color: showCorrectHighlight ? Colors.yellow.shade200 : tileColor,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 136) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [?leading, label, readButton],
                  );
                }

                return Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ],
                    Expanded(child: label),
                    readButton,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.number, this.color});

  final int number;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: 16,
      backgroundColor: color ?? Colors.teal,
      foregroundColor: color == null ? Colors.white : Colors.black,
      child: Text('$number', style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }
}

class _CheckButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onPressed;

  const _CheckButton({required this.enabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12.0),
      child: ElevatedButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: const Icon(Icons.check, size: 36),
        label: Padding(
          padding: EdgeInsets.symmetric(vertical: 12.0),
          child: Text('Kiểm tra', style: textTheme.displayMedium?.copyWith(
            color: enabled
                ? Colors.white
                : Colors.teal[700],
          )),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.teal,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final int status;

  const _StatusBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    if (status == WeekPracticeLessonViewModel.undone) return const SizedBox.shrink();

    final isCorrect = status == WeekPracticeLessonViewModel.correct;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isCorrect ? Colors.green.shade100 : Colors.red.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        isCorrect ? 'Chính xác!' : 'Em hãy thử lại nhé!',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: isCorrect ? Colors.green.shade800 : Colors.red.shade800,
        ),
      ),
    );
  }
}