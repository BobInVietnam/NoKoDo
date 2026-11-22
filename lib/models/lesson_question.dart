
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';



class LessonQuestion {
  final int id;
  final String question;
  final int type;
  final List<String>? choices;
  final List<String>? answer;
  final List<String> hint;

  const LessonQuestion({
      required this.id,
      required this.question,
      required this.type,
      this.choices,
      this.answer,
      this.hint = const [],
    });

  bool isCorrectAnswer(List<String> inputs) {
    final expected = answer ?? const <String>[];
    switch (type) {
      case 0: // text: matches any accepted answer (trimmed, case-insensitive)
        if (inputs.isEmpty) return false;
        final given = inputs.first.trim().toLowerCase();
        return expected.any((a) => a.trim().toLowerCase() == given);
      case 1: // choices: exactly the set of correct choices
        return setEquals(inputs.toSet(), expected.toSet());
      case 2: // order: same sequence as the original list
        return listEquals(inputs, expected);
      case 3: // match: inputs[i] = right-column item chosen for left item i
        final half = expected.length ~/ 2;
        return listEquals(inputs, expected.sublist(half));
      case 4: // passage selection: same words in any order
        final selectedWords = inputs.map((word) => word.trim().toLowerCase()).toList()
          ..sort();
        final expectedWords = expected.map((word) => word.trim().toLowerCase()).toList()
          ..sort();
        return listEquals(selectedWords, expectedWords);
      case 5: // prompt: doesn't need answer
        return true;
      default:
        return false;
    }
  }

  factory LessonQuestion.fromMap(Map<String, dynamic> map) {
    final type = map['type'] as int;
    final choices = List<String>.from(map['choices'] as List);
    final answer = type == 2 || type == 3
        ? choices
        : List<String>.from(map['answer'] as List);
    return LessonQuestion(
      id: map['id'] as int,
      question: map['question'] as String,
      type: type,
      choices: choices,
      answer: answer,
      hint: List<String>.unmodifiable(
        ((map['hint'] as List?) ?? const [])
            .whereType<String>()
            .map((phrase) => phrase.trim())
            .where((phrase) => phrase.isNotEmpty),
      ),
    );
  }
}
