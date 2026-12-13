import 'dart:convert';
import 'dart:io' show File, Platform;
import 'package:cross_file/cross_file.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/cupertino.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:nodyslexia/models/student.dart';
import 'package:nodyslexia/models/test.dart';
import 'package:nodyslexia/models/lesson.dart';
import 'package:nodyslexia/models/session.dart';
import 'package:nodyslexia/data/persistence.dart';
import 'package:nodyslexia/data/remote_database.dart';
import 'package:nodyslexia/models/unit.dart';
import 'package:nodyslexia/utils/trial_logger.dart';
import 'package:nodyslexia/models/converted_file.dart';
import 'package:nodyslexia/models/dictionary_entry.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

typedef DictionarySyncStatus = ({
  bool updating,
  double progress,
  String message,
});

class RepoManager extends ChangeNotifier {
  final RemoteDatabase onlineDatabase;
  final LocalDatabase database;
  final _secureStorage = const FlutterSecureStorage();

  late final TrialLogger trialLogger = TrialLogger(this);

  Student? currentStudent;
  Session? currentSession;
  String? remoteDictVersion;
  String appVersion = "undefined";
  String webVersion = "undefined";

  final _dictionarySyncStatus = ValueNotifier<DictionarySyncStatus>(
    (updating: false, progress: 0, message: ''),
  );
  ValueListenable<DictionarySyncStatus> get dictionarySyncStatus =>
      _dictionarySyncStatus;
  Future<void>? _dictionarySync;

  // Constructor Injection: Pass the dependencies here
  RepoManager({required this.onlineDatabase, required this.database});

  Future<Session?> createSession({
    String? examinerId,
    String? siteId,
    required double screenWidth,
    required double screenHeight,
  }) async {
    if (currentStudent == null) return null;

    final now = DateTime.now();
    final dateStr =
        "${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}";

    final String formattedSid = currentStudent?.getFormattedSid() ?? "S0";
    final String sessionId = "${formattedSid}_$dateStr";

    final String deviceOs = kIsWeb ? 'web' : Platform.operatingSystem;

    currentSession = Session(
      studentId: currentStudent!.uid,
      sessionId: sessionId,
      sessionStartTime: now,
      examinerId:
          (examinerId != null && examinerId.trim().isNotEmpty)
              ? examinerId.trim()
              : null,
      siteId:
          (siteId != null && siteId.trim().isNotEmpty) ? siteId.trim() : null,
      device: deviceOs,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      appVersion: appVersion,
      webVersion: webVersion,
      completed: false,
    );

    debugPrint("SESSION: Created session ${currentSession!.sessionId}");
    await database.saveSession(currentSession!);
    try {
      await onlineDatabase.sendSession(currentSession!);
    } catch (e) {
      debugPrint("SESSION: Online sync failed: $e");
    }
    notifyListeners();
    return currentSession;
  }

  Future<void> completeCurrentSession({bool reportSyncFailure = false}) async {
    if (currentSession != null && !currentSession!.completed) {
      currentSession!.sessionEndTime = DateTime.now();
      currentSession!.completed = true;
      debugPrint(
        "SESSION: Completed session ${currentSession!.sessionId} at ${currentSession!.sessionEndTime}",
      );
      await database.saveSession(currentSession!);
      try {
        await onlineDatabase.sendSession(currentSession!).timeout(_unitSyncTimeout);
      } catch (e) {
        debugPrint("SESSION: Online completion sync failed: $e");
        if (reportSyncFailure) rethrow;
      }
      notifyListeners();
    }
  }

  Future<void> saveStudentSettings(Map<String, dynamic> settingsMap) async {
    if (currentStudent == null) return;
    currentStudent!.settings = settingsMap;
    try {
      await onlineDatabase.sendUserSettings(currentStudent!.uid, settingsMap);
      debugPrint(
        "SETTINGS: Online settings synced successfully for ${currentStudent!.uid}",
      );
    } catch (e) {
      debugPrint("SETTINGS: Failed to sync settings online: $e");
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    try {
      final Map<String, Object?>? currentUserMap = await onlineDatabase
          .studentLogin(email, password);

      if (currentUserMap == null) {
        throw Exception("Email hoặc mật khẩu không chính xác.");
      }

      final String? token = currentUserMap['token'] as String?;
      if (token != null) {
        await _secureStorage.write(key: 'jwt_token', value: token);
        await _secureStorage.write(
          key: 'last_active_time',
          value: DateTime.now().millisecondsSinceEpoch.toString(),
        );
      }

      currentStudent = Student.fromMap(currentUserMap);

      notifyListeners();
    } catch (e) {
      debugPrint('Authentication Error: $e');
      rethrow;
    }
  }

  Future<void> signOut() async {
    try {
      await completeCurrentSession(reportSyncFailure: true);
    } finally {
      try {
        await Future.wait([
          _secureStorage.delete(key: 'jwt_token'),
          _secureStorage.delete(key: 'last_active_time'),
        ]);
      } finally {
        onlineDatabase.setToken(null);
        currentStudent = null;
        currentSession = null;
        notifyListeners();
      }
    }
  }

  Future<bool> tryAutoLogin() async {
    try {
      final token = await _secureStorage.read(key: 'jwt_token');
      final lastActiveStr = await _secureStorage.read(key: 'last_active_time');

      if (token == null || lastActiveStr == null) {
        return false;
      }

      final lastActive = int.tryParse(lastActiveStr);
      if (lastActive == null) {
        return false;
      }

      final difference = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(lastActive),
      );
      // Inactivity timeout: 24 hours
      if (difference.inHours >= 24) {
        debugPrint("TESTING: Session expired due to inactivity.");
        await _secureStorage.delete(key: 'jwt_token');
        await _secureStorage.delete(key: 'last_active_time');
        return false;
      }

      // Verify token with backend
      final Map<String, Object?>? studentMap = await onlineDatabase
          .verifySession(token);
      if (studentMap == null) {
        debugPrint("TESTING: Invalid token on backend session check.");
        await _secureStorage.delete(key: 'jwt_token');
        await _secureStorage.delete(key: 'last_active_time');
        return false;
      }

      // Update session last active time
      await _secureStorage.write(
        key: 'last_active_time',
        value: DateTime.now().millisecondsSinceEpoch.toString(),
      );

      currentStudent = Student.fromMap(studentMap);

      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - lastActive > 24 * 60 * 60 * 1000) {
        signOut();
        return false;
      }

      onlineDatabase.setToken(token);
      final profile = await onlineDatabase.verifySession(token);
      if (profile != null) {
        currentStudent = Student.fromMap(profile);
        await _secureStorage.write(
          key: 'last_active_time',
          value: now.toString(),
        );
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("TESTING: Auto-login failed: $e");
      return false;
    }
  }

  Future<String?> getSystemConfig() async {
    if (currentStudent == null) return null;

    try {
      final configs = await onlineDatabase.getSystemConfig();
      remoteDictVersion = configs['dictVersion'] ?? 'v1';
      appVersion = configs['appVersion'] ?? appVersion;
      webVersion = configs['webVersion'] ?? webVersion;
      return remoteDictVersion;
    } catch (e) {
      debugPrint('Failed to fetch system config: $e');
      return null;
    }
  }

  Future<void> syncDictionary() {
    if (currentStudent == null) return Future.value();
    return _dictionarySync ??= _syncDictionary().whenComplete(() {
      _dictionarySync = null;
    });
  }

  Future<void> _syncDictionary() async {
    try {
      final version = await getSystemConfig();
      if (version == null || await database.getConfig('dictVersion') == version) {
        return;
      }

      _dictionarySyncStatus.value = (
        updating: true,
        progress: 0,
        message: 'Đang tải dữ liệu từ máy chủ...',
      );
      final data = await onlineDatabase.getDictionaryData();
      final rows = (data['entries'] as List).cast<Map<String, dynamic>>();
      final entries = rows.map(DictionaryEntry.fromMap).toList();

      final directory = kIsWeb || entries.isEmpty
          ? null
          : await getApplicationDocumentsDirectory();
      for (var i = 0; i < entries.length; i++) {
        final imageData = rows[i]['imageData'] ?? rows[i]['image_data'];
        final imageName = entries[i].imageName;
        if (directory != null &&
            imageData is String &&
            imageData.isNotEmpty &&
            imageName.isNotEmpty &&
            imageName == p.basename(imageName) &&
            imageName != '.' &&
            imageName != '..') {
          final file = File(p.join(directory.path, imageName));
          await file.writeAsBytes(base64Decode(imageData));
        }
        _dictionarySyncStatus.value = (
          updating: true,
          progress: (i + 1) / entries.length,
          message: 'Đang xử lý từ vựng: ${i + 1}/${entries.length}...',
        );
      }

      await database.replaceDictionary(entries, version);
      _dictionarySyncStatus.value = (
        updating: false,
        progress: 1,
        message: 'Hoàn thành!',
      );
    } catch (e) {
      debugPrint('Error updating dictionary: $e');
      _dictionarySyncStatus.value = (
        updating: false,
        progress: 0,
        message: 'Lỗi cập nhật: $e',
      );
    }
  }

  Future<Map<String, dynamic>> getRawStatistics() async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("Fetching statistics for student: ${currentStudent!.uid}");
    try {
      final stats = await onlineDatabase.getStudentStatistics(
        currentStudent!.uid,
      );
      saveRawStatistics(stats);
      return stats;
    } catch (e) {
      debugPrint("Offline: Fetching statistics from local database...: $e");
      final cached = await database.getConfig(
        'statistics_${currentStudent!.uid}',
      );
      if (cached != null) {
        return jsonDecode(cached) as Map<String, dynamic>;
      }
      throw Exception(
        "Không có kết nối mạng và không có dữ liệu thống kê ngoại tuyến.",
      );
    }
  }

  Future<void> saveRawStatistics(Map<String, dynamic> stats) async {
    await database.setConfig(
      'statistics_${currentStudent!.uid}',
      jsonEncode(stats),
    );
  }

  Future<List<TestInfo>> getTestList(String unitId) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint(
      "TESTING: RepoMan getting data...${currentStudent?.uid} in ${currentStudent?.classid}",
    );
    final List<Map<String, Object?>> testList = await onlineDatabase
        .getTestList(currentStudent!.uid, unitId);
    debugPrint("TESTING: RepoMan got data");
    return testList.map((map) => TestInfo.fromMap(map)).toList();
  }

  Future<List<Lesson>> getLessonList(String unitId, int category) async {
    debugPrint(
      "TESTING: RepoMan getting lesson list...${currentStudent?.uid} in ${currentStudent?.classid}",
    );
    try {
      if (currentStudent == null) throw Exception("No student logged in.");
      final List<Map<String, Object?>> lessonList = await onlineDatabase
          .getLessonList(currentStudent!.uid, unitId, category);
      final lessons = lessonList.map((map) => Lesson.fromMap(map)).toList();
      await database.saveLessons(lessons);
      return lessons;
    } catch (e) {
      debugPrint("Offline: Fetching lessons from local database...: $e");
      final localLessons = await database.getAllLessons();
      if (localLessons.isNotEmpty) {
        return localLessons;
      }
      throw Exception(
        "Không có kết nối mạng và không có dữ liệu bài học ngoại tuyến.",
      );
    }
  }

  Future<Test> getTestDetailsAndQuestions(String testId) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan getting test data...$testId");
    Map<String, Object?> test = await onlineDatabase.getTestDetails(
      testId,
      currentStudent!.uid,
    );
    debugPrint("TESTING: RepoMan got test data");
    final List<Map<String, Object?>> questionsList =
        List<Map<String, Object?>>.from(test['questions'] as List);
    test['questions'] =
        questionsList.map((map) => Question.fromMap(map)).toList();
    return Test.fromMap(test);
  }

  Future<void> sendTestSessionStatus(TestSession testSession) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan sending test session data...");
    await onlineDatabase.sendTestSessionStatus(testSession);
  }

  Future<void> sendTestAnswers(
    TestSession testSession,
    Map<String, dynamic> answersList,
  ) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan sending test answers data...");
    Map<String, Object?> answersMapList = <String, Object?>{
      'studentId': testSession.studentId,
      'testId': testSession.testId,
      'startTime': testSession.startTime,
      'answers': [],
    };
    for (final entry in answersList.entries) {
      final Map<String, Object?> answerMap = {
        'questionId': entry.key,
        'answer': entry.value,
      };
      (answersMapList['answers'] as List).add(answerMap);
    }
    await onlineDatabase.sendTestAnswers(answersMapList);
  }

  Future<void> sendUsageTime(int totalUsageTime) async {
    if (currentStudent == null) return;
    debugPrint("TESTING: RepoMan sending usage time data...");
    final cached = await database.getConfig(
      'statistics_${currentStudent!.uid}',
    );
    if (cached != null) {
      var stats = jsonDecode(cached) as Map<String, dynamic>;
      stats['totalUsageTime'] = totalUsageTime;
      await saveRawStatistics(stats);
      debugPrint("TESTING: RepoMan saved usage time to cache");
    }

    await onlineDatabase.sendUsageTime(totalUsageTime, currentStudent!.uid);
  }

  Future<void> sendLessonResult(
    String lessonId,
    Map<String, dynamic> results,
  ) async {
    if (currentStudent == null) return;

    debugPrint("TESTING: RepoMan sending lesson result data...");
    await onlineDatabase.sendLessonResult(
      currentStudent!.uid,
      lessonId,
      results,
    );
  }

  Future<void> sendCustomLesson(ConvertedFile file, String email, String password) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan sending custom lesson data...");
    await onlineDatabase.sendCustomLesson(currentStudent!.uid, file, email, password);
  }

  Future<void> sendAudioFile(XFile audioFile) async {
    if (kIsWeb) {
      debugPrint("Saving audio file to device");
      final bytes = await audioFile.readAsBytes();
      final recordingName = audioFile.name;
      await FileSaver.instance.saveFile(
        name: recordingName,
        bytes: bytes, // or file / filePath / link
        mimeType: MimeType.webm,
      );
    } else {
      final bytes = await audioFile.readAsBytes();
      final recordingName = audioFile.name;
      await FileSaver.instance.saveFile(
        name: recordingName,
        bytes: bytes,
        mimeType: MimeType.mp4Audio,
      );
    }

    try {
      if (currentStudent == null) throw Exception("No student logged in.");

      debugPrint("TESTING: RepoMan sending audio data...");
      await onlineDatabase.sendAudioFile(
        audioFile,
        currentStudent!.uid,
        trialId: trialLogger.currentTrial?.trialId,
      );
    } catch (error) {
      debugPrint("$error");
      rethrow;
    }
  }

  Future<void> sendCustomSettings(
    String unitId,
    Map<String, Object?> settings,
  ) async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan sending custom unit settings...");
    await onlineDatabase.sendCustomSettings(
      currentStudent!.uid,
      unitId,
      settings,
    );
  }

  Future<Map<String, dynamic>> getCustomSettings(String unitId) async {
    final student = currentStudent;
    if (student == null) return {};

    try {
      debugPrint("TESTING: RepoMan sending custom unit settings...");
      Map<String, dynamic> customSettings = await onlineDatabase
          .getCustomSettings(student.uid, unitId)
          .timeout(_unitSyncTimeout);
      return customSettings;
    } catch (error) {
      debugPrint("$error");
      return {};
    }
  }

  Future<void> sendHighlightList() async {
    if (currentStudent == null) throw Exception("No student logged in.");

    debugPrint("TESTING: RepoMan sending highlighted words list...");
    final highlightedWords = await database.getAllHighlights();
    await onlineDatabase.sendHighlightList(
      currentStudent!.uid,
      highlightedWords,
    );
  }

  static const _unitSyncTimeout = Duration(seconds: 10);

  Future<T> _syncUnitData<T>({
    required String key,
    Future<Object> Function()? fetch,
    required T Function(Object? json) decode,
    VoidCallback? onOffline,
  }) async {
    if (fetch == null) {
      final cached = await database.getConfig(key);
      if (cached == null) throw StateError('No saved unit data for $key.');
      return decode(jsonDecode(cached));
    }

    late final Object response;
    late final T data;
    try {
      response = await fetch().timeout(_unitSyncTimeout);
      data = decode(response);
    } catch (error) {
      debugPrint('Unit sync failed: $error');
      final cached = await database.getConfig(key);
      if (cached == null) rethrow;
      final offlineData = decode(jsonDecode(cached));
      onOffline?.call();
      return offlineData;
    }

    try {
      await database.setConfig(key, jsonEncode(response));
    } catch (error) {
      debugPrint('Unable to save unit data locally: $error');
    }
    return data;
  }

  Future<List<Unit>> getUnitList({VoidCallback? onOffline}) async {
    final student = currentStudent;
    final key = student == null
        ? await database.getLatestUnitListKey()
        : 'unit_list_${jsonEncode([student.uid, student.classid])}';
    if (key == null) throw StateError('No unit list saved on this device.');

    return _syncUnitData(
      key: key,
      fetch: student == null
          ? null
          : () => onlineDatabase.getUnitList(student.uid, student.classid),
      decode: (json) => (json as List)
          .map((unit) => Unit.fromMap(Map<String, Object?>.from(unit as Map)))
          .toList(),
      onOffline: onOffline,
    );
  }

  Future<Map<String, dynamic>> getUnitDetail(
    String unitId, {
    VoidCallback? onOffline,
  }) async {
    final student = currentStudent;
    final List<dynamic> scope;
    if (student == null) {
      final listKey = await database.getLatestUnitListKey();
      if (listKey == null) throw StateError('No unit list saved on this device.');
      scope = jsonDecode(listKey.substring('unit_list_'.length)) as List;
    } else {
      scope = [student.uid, student.classid];
    }

    return _syncUnitData(
      key: 'unit_detail_${jsonEncode([...scope, unitId])}',
      fetch: student == null
          ? null
          : () => onlineDatabase.getUnitDetails(student.uid, unitId),
      decode: (json) {
        final unit = Map<String, dynamic>.from(json as Map);
        for (final field in [
          'name', 'readingContent', 'shortenedReadingContent', 'author',
        ]) {
          if (unit[field] is! String) {
            throw FormatException('Invalid unit field: $field');
          }
        }
        for (final lesson in unit['lessons'] as List) {
          Lesson.fromMap(Map<String, dynamic>.from(lesson as Map));
        }
        return unit;
      },
      onOffline: onOffline,
    );
  }
}
