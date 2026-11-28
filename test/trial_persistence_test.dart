import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodyslexia/data/database.dart' show AppDatabase;
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/remote_database.dart';
import 'package:nodyslexia/data/repository_manager.dart';
import 'package:nodyslexia/models/event_log.dart';
import 'package:nodyslexia/models/session.dart';
import 'package:nodyslexia/models/trial_log.dart';

class _FailingRemote implements RemoteDatabase {
  final uploadStarted = Completer<void>();
  final upload = Completer<void>();

  @override
  Future<void> sendTrialLog(TrialLog trial) async {}

  @override
  Future<void> sendEventLogsBatch(List<EventLog> events) {
    uploadStarted.complete();
    return upload.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('completed trial and events are saved before a failed upload', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final local = TestLocalDatabase.withDatabase(db);
    final remote = _FailingRemote();
    final session = Session(
      studentId: 'student',
      sessionId: 'session',
      sessionStartTime: DateTime(2026),
      device: 'test',
      screenWidth: 800,
      screenHeight: 600,
      appVersion: 'test',
      webVersion: 'test',
    );
    await local.saveSession(session);
    final repo = RepoManager(onlineDatabase: remote, database: local)
      ..currentSession = session;
    final logger = repo.trialLogger;
    final trial = logger.startTrial(
      trialType: 'READING',
      trialCode: 'r',
      trialName: 'Reading',
    )!;
    final event = logger.logEvent(
      eventType: 'TTS_START',
      eventCode: 'ttsstart',
      payload: {'content': 'Example'},
    )!;

    final completion = logger.endTrial(
      validTrial: false,
      assistanceGiven: true,
      interrupted: true,
      technicalIssue: true,
      invalidReason: 'test reason',
      comment: 'test comment',
    );
    await remote.uploadStarted.future;
    remote.upload.completeError(StateError('offline'));

    final saved = (await local.getTrialLogById(trial.trialId))!;
    final events = await local.getEventLogsByTrial(trial.trialId);
    expect(saved.sessionId, session.sessionId);
    expect(saved.trialStartTime, trial.trialStartTime);
    expect(saved.validTrial, isFalse);
    expect(saved.assistanceGiven, isTrue);
    expect(saved.interrupted, isTrue);
    expect(saved.technicalIssue, isTrue);
    expect(saved.invalidReason, 'test reason');
    expect(saved.comment, 'test comment');
    expect(events, hasLength(2));
    expect(events.singleWhere((e) => e.eventId == event.eventId).payloadJson,
        {'content': 'Example'});
    expect(saved.trialEndTime,
        events.singleWhere((e) => e.eventType == 'END').eventTimestamp);
    await completion;
  });
}
