import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodyslexia/data/database.dart' show AppDatabase;
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/remote_database.dart';
import 'package:nodyslexia/data/repository_manager.dart';

class _UnusedRemote implements RemoteDatabase {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('offline units use the most recently saved list and its details', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = TestLocalDatabase.withDatabase(db);
    final repo = RepoManager(onlineDatabase: _UnusedRemote(), database: local);
    addTearDown(repo.dispose);

    const unit = {
      'id': 'unit',
      'name': 'Unit',
      'description': '',
      'dateCreated': 0,
      'readingContent': 'Saved passage',
      'shortenedReadingContent': '',
      'author': '',
    };
    const first = 'unit_list_["first","class"]';
    const second = 'unit_list_["second","class"]';
    await local.setConfig(first, jsonEncode([unit]));
    await local.setConfig(second, jsonEncode([]));
    await local.setConfig(first, jsonEncode([unit]));
    await local.setConfig(
      'unit_detail_["first","class","unit"]',
      jsonEncode({...unit, 'lessons': []}),
    );

    expect((await repo.getUnitList()).single.id, 'unit');
    expect((await repo.getUnitDetail('unit'))['readingContent'], 'Saved passage');
    expect(await repo.getCustomSettings('unit'), isEmpty);
    await expectLater(repo.getUnitDetail('missing'), throwsStateError);
  });
}
