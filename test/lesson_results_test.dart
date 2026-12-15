import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/remote_database.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/modules/letter_search/letter_search_viewmodel.dart';
import 'package:nodyslexia/modules/week_practice/practice_widgets/wp_lesson_viewmodel.dart';

class _UnusedLocal implements LocalDatabase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedRemote implements RemoteDatabase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ResultRepository extends RepoManager {
  _ResultRepository()
    : super(database: _UnusedLocal(), onlineDatabase: _UnusedRemote());

  final uploads = <({String lessonId, String unitId, Map<String, dynamic> results})>[];

  Completer<void>? firstUpload;

  @override
  Future<void> sendLessonResult(
    String lessonId,
    Map<String, dynamic> results, {
    required String unitId,
  }) async {
    uploads.add((lessonId: lessonId, unitId: unitId, results: results));
    if (uploads.length == 1) await firstUpload?.future;
  }
}

void main() {
  test('Week Practice sends the latest result once on exit', () async {
    final repo = _ResultRepository()..firstUpload = Completer<void>();
    addTearDown(repo.dispose);
    final viewModel = WeekPracticeLessonViewModel(repo, '9');
    addTearDown(viewModel.dispose);
    viewModel.setLessons([
      Lesson.fromMap({
        'id': 12,
        'name': 'Practice',
        'type': 2,
        'category': 1,
        'description': '',
        'difficulty': 0,
        'dateCreated': 0,
        'content': {
          'questions': [
            for (var index = 0; index < 5; index++)
              {
                'id': index,
                'question': 'Question',
                'type': 0,
                'choices': <String>[],
                'answer': ['answer'],
              },
          ],
        },
      }),
    ]);
    viewModel.selectLesson(0);
    for (var index = 0; index < 3; index++) {
      viewModel.onQuestionPageChanged(index);
      viewModel.submitAnswer(['answer']);
    }
    viewModel.onQuestionPageChanged(3);
    viewModel.submitAnswer(['wrong']);
    expect(repo.uploads, isEmpty);

    viewModel.submitAnswer(['answer']);
    final upload = repo.uploads.single;
    expect(upload.lessonId, '12');
    expect(upload.unitId, '9');
    expect(upload.results, {
      'completed': true,
      'completedQuestions': 4,
      'totalQuestions': 5,
    });

    viewModel.onQuestionPageChanged(4);
    viewModel.submitAnswer(['answer']);
    expect(repo.uploads, hasLength(1));

    viewModel.quitLesson();
    viewModel.quitLesson();
    expect(repo.uploads, hasLength(1));
    repo.firstUpload!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(repo.uploads, hasLength(2));
    expect(repo.uploads.last.results['completedQuestions'], 5);
  });

  testWidgets('Letter Search updates completed rounds once on exit', (tester) async {
    final repo = _ResultRepository();
    addTearDown(repo.dispose);
    final viewModel = LetterSearchViewModel(
      lessonId: '13',
      lessonName: 'Letter Search',
      unitId: '9',
      repoManager: repo,
      content: [LetterSearchViewModel.defaultMockContent.first],
    );
    addTearDown(viewModel.dispose);

    await tester.pump(const Duration(seconds: 3));
    viewModel.handleCellTap(viewModel.targetRow, viewModel.targetCol);
    viewModel.handleCellTap(viewModel.targetRow, viewModel.targetCol);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(repo.uploads.single.lessonId, '13');
    expect(repo.uploads.single.unitId, '9');
    expect(repo.uploads.single.results['results'], hasLength(1));

    await viewModel.syncLessonResultIfCompleted(onExit: true);
    await viewModel.syncLessonResultIfCompleted(onExit: true);
    expect(repo.uploads, hasLength(2));
    expect(repo.uploads.last.results, repo.uploads.first.results);
  });
}
