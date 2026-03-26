import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/student.dart';
import '../models/stage.dart';
import '../models/session.dart';
import '../services/excel_service.dart';

class AttendanceProvider with ChangeNotifier {
  List<Student> _students = [];
  bool _isLoading = false;
  String? _loadedFileName;

  List<Student> get students => _students;
  List<Student> get activeStudents =>
      _students.where((s) => !s.isArchived).toList();
  bool get isLoading => _isLoading;
  String? get loadedFileName => _loadedFileName;
  bool get isSessionActive => _currentSessionKey != null;

  final ExcelService _excelService = ExcelService();

  final List<Stage> _stages = [
    // First Year
    Stage(
      id: '8',
      name: 'صباحي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/edit?gid=1312996092#gid=1312996092',
    ),
    Stage(
      id: '9',
      name: 'مسائي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/edit?gid=239078483#gid=239078483',
    ),
    // Second Year
    Stage(
      id: '4',
      name: 'صباحي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=1469830585',
    ),
    Stage(
      id: '5',
      name: 'مسائي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=819845133',
    ),
    // Third Year
    Stage(
      id: '1',
      name: 'صباحي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=0',
    ),
    Stage(
      id: '2',
      name: 'مسائي (A)',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=367643521',
    ),
    Stage(
      id: '3',
      name: 'مسائي (B)',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=27508277',
    ),
    // Fourth Year
    Stage(
      id: '6',
      name: 'صباحي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=1913467501',
    ),
    Stage(
      id: '7',
      name: 'مسائي',
      url:
          'https://docs.google.com/spreadsheets/d/1_vweaaGzqjJndSnMy1UFBqVNJ5Ksc0NCUCoXQUbtQmg/export?format=csv&gid=307358702',
    ),
  ];

  Stage? _currentStage;
  String? _currentSessionKey;
  String _currentLectureType = 'نظري'; // Default to Theory

  // Persistent Session Metadata
  Map<String, Session> _sessions = {};
  Session? _viewingSession; // The session currently being viewed from history
  DateTime? _lastUpdateCheck;

  Stage? get currentStage => _currentStage;
  String? get currentSessionKey => _currentSessionKey;
  String get currentLectureType {
    if (_viewingSession != null) return _viewingSession!.lectureType;
    return _currentLectureType;
  }

  List<Stage> get stages => _stages;

  AttendanceProvider() {
    _loadFromLocal();
  }

  // Settings Fields
  String _lecturerName = "";
  String _academicTitle = "";
  Map<String, String> _subjectNames = {}; // Per-stage subject names
  Map<String, int> _lectureNumbers = {}; // Per-stage lecture numbers

  // Update Notification Logic
  Set<String> _stagesWithUpdates = {};
  bool _isCheckingUpdates = false;

  Set<String> get stagesWithUpdates => _stagesWithUpdates;
  bool get isCheckingUpdates => _isCheckingUpdates;

  Future<void> checkForUpdates() async {
    if (_isCheckingUpdates) return;
    _isCheckingUpdates = true;
    notifyListeners();

    try {
      Set<String> newUpdates = {};
      for (var stage in _stages) {
        try {
          // Fetch remote list
          List<Student> cloudStudents = await _excelService
              .fetchStudentsFromUrl(stage.url);

          // Get local list
          List<Student> localList = _cachedStudents[stage.id] ?? [];

          // Compare logic: Is there any difference in student count or names?
          if (cloudStudents.length !=
              localList.where((s) => !s.isArchived).length) {
            newUpdates.add(stage.id);
            continue;
          }

          // Check for name/note changes
          Map<String, Student> localMap = {for (var s in localList) s.name: s};
          for (var cloudStudent in cloudStudents) {
            if (!localMap.containsKey(cloudStudent.name)) {
              newUpdates.add(stage.id);
              break;
            }
            // Check notes
            if (cloudStudent.notes != localMap[cloudStudent.name]!.notes) {
              newUpdates.add(stage.id);
              break;
            }
          }
        } catch (e) {
          debugPrint("Error checking updates for ${stage.name}: $e");
          // If update check fails (e.g. network error), preserve the existing update marker if it exists
          if (_stagesWithUpdates.contains(stage.id)) {
            newUpdates.add(stage.id);
          }
        }
      }
      _stagesWithUpdates = newUpdates;
      _lastUpdateCheck = DateTime.now();
      await _saveToLocal();
    } catch (e) {
      debugPrint("Global update check error: $e");
    } finally {
      _isCheckingUpdates = false;
      notifyListeners();
    }
  }

  // Getters
  String get lecturerName => _lecturerName;
  String get academicTitle => _academicTitle;
  String get subjectName {
    if (_currentStage == null) return "";
    return _subjectNames[_currentStage!.id] ?? "";
  }

  int _getSessionCountForStage(String stageId) {
    return _sessions.values.where((s) => s.stageId == stageId).length;
  }

  int get currentLectureNumber {
    if (_viewingSession != null) return _viewingSession!.lectureNumber;
    if (_currentStage == null) return 1;
    // The number of the current active session should be the count of sessions for this stage
    int count = _getSessionCountForStage(_currentStage!.id);
    return count > 0 ? count : 1;
  }

  String getSessionName(String key) {
    if (_sessions.containsKey(key)) {
      final session = _sessions[key]!;
      return "محاضرة ${session.lectureNumber} - ${session.lectureType}";
    }
    // Fallback if no metadata (old sessions)
    return getFormattedDate(key);
  }

  String getFormattedDate(String key) {
    try {
      DateTime dt = DateTime.parse(key);
      return DateFormat('yyyy/MM/dd hh:mm a').format(dt);
    } catch (e) {
      return key;
    }
  }

  String getSubjectForStage(String stageId) {
    return _subjectNames[stageId] ?? '';
  }

  // Setters
  void updateSubjectForStage(String stageId, String subject) {
    _subjectNames[stageId] = subject;
    _saveToLocal();
    notifyListeners();
  }

  void updateLecturerInfo(String name, String title) {
    _lecturerName = name;
    _academicTitle = title;
    _saveToLocal();
    notifyListeners();
  }

  void updateLectureType(String type) {
    if (_viewingSession != null) {
      // If viewing a past session, update ITS metadata
      _sessions[_viewingSession!.key] = Session(
        key: _viewingSession!.key,
        stageId: _viewingSession!.stageId,
        lectureNumber: _viewingSession!.lectureNumber,
        lectureType: type,
      );
      _viewingSession = _sessions[_viewingSession!.key];
    } else {
      _currentLectureType = type;
      // ALSO update current session metadata if it exists!
      if (_currentSessionKey != null &&
          _sessions.containsKey(_currentSessionKey!)) {
        final currentSess = _sessions[_currentSessionKey!]!;
        _sessions[_currentSessionKey!] = Session(
          key: currentSess.key,
          stageId: currentSess.stageId,
          lectureNumber: currentSess.lectureNumber,
          lectureType: type,
        );
      }
    }
    _saveToLocal();
    notifyListeners();
  }

  final Map<String, List<Student>> _cachedStudents =
      {}; // Cache for each stage ID

  Future<void> _saveToLocal() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/attendance_data_v2.json');

      // Update cache with current list before saving
      if (_currentStage != null) {
        _cachedStudents[_currentStage!.id] = _students;
      }

      // Serialize the map: ID -> List of Maps
      Map<String, dynamic> data = {
        'currentSessionKey': _currentSessionKey,
        'currentLectureType': _currentLectureType,
        'currentStage': _currentStage?.toMap(),
        'cachedStudents': _cachedStudents.map(
          (key, value) => MapEntry(key, value.map((s) => s.toMap()).toList()),
        ),
        // Settings
        'lecturerName': _lecturerName,
        'academicTitle': _academicTitle,
        'subjectNames': _subjectNames,
        'lectureNumbers': _lectureNumbers,
        'timestamp': DateTime.now().toIso8601String(),
        'sessions': _sessions.map((key, value) => MapEntry(key, value.toMap())),
        'stagesWithUpdates': _stagesWithUpdates.toList(),
        'lastUpdateCheck': _lastUpdateCheck?.toIso8601String(),
      };

      await file.writeAsString(jsonEncode(data));
    } catch (e) {
      debugPrint("Error saving local data: $e");
    }
  }

  Future<void> _loadFromLocal() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final file = File('${directory.path}/attendance_data_v2.json');

      if (await file.exists()) {
        String content = await file.readAsString();
        Map<String, dynamic> data = jsonDecode(content);

        // Load Cache
        if (data['cachedStudents'] != null) {
          Map<String, dynamic> cacheMap = data['cachedStudents'];
          cacheMap.forEach((key, value) {
            _cachedStudents[key] = (value as List)
                .map((item) => Student.fromMap(item))
                .toList();
          });
        }

        if (data['currentStage'] != null) {
          _currentStage = Stage.fromMap(data['currentStage']);
          // Restore students for this stage
          if (_currentStage != null &&
              _cachedStudents.containsKey(_currentStage!.id)) {
            _students = _cachedStudents[_currentStage!.id]!;
            _loadedFileName =
                _currentStage!.name; // Also restore loadedFileName
          }
        }

        if (data['currentSessionKey'] != null) {
          _currentSessionKey = data['currentSessionKey'];
        }

        if (data['currentLectureType'] != null) {
          _currentLectureType = data['currentLectureType'];
        }

        // Load Settings
        _lecturerName = data['lecturerName'] ?? "";
        _academicTitle = data['academicTitle'] ?? "";

        // Load subject names (new format) or migrate from old format
        if (data['subjectNames'] != null) {
          _subjectNames = Map<String, String>.from(data['subjectNames']);
        } else if (data['subjectName'] != null) {
          // Migrate old single subject to current stage if available
          if (_currentStage != null &&
              data['subjectName'].toString().isNotEmpty) {
            _subjectNames[_currentStage!.id] = data['subjectName'];
          }
        }

        // Load lecture numbers (new format) or migrate from old format
        if (data['lectureNumbers'] != null) {
          _lectureNumbers = Map<String, int>.from(data['lectureNumbers']);
        } else if (data['currentLectureNumber'] != null) {
          // Migrate old single number to current stage if available
          if (_currentStage != null) {
            _lectureNumbers[_currentStage!.id] = data['currentLectureNumber'];
          }
        }

        // Load persistend sessions
        if (data['sessions'] != null) {
          Map<String, dynamic> sessionsMap = data['sessions'];
          _sessions = sessionsMap.map(
            (key, value) => MapEntry(key, Session.fromMap(value)),
          );

          // Migration: Assign stageId if empty by checking cached students
          _sessions.forEach((key, session) {
            if (session.stageId.isEmpty) {
              for (var entry in _cachedStudents.entries) {
                if (entry.value.any((std) => std.history.containsKey(key))) {
                  _sessions[key] = Session(
                    key: key,
                    stageId: entry.key,
                    lectureNumber: session.lectureNumber,
                    lectureType: session.lectureType,
                  );
                  break;
                }
              }
            }
          });
        }

        if (data['stagesWithUpdates'] != null) {
          _stagesWithUpdates = Set<String>.from(data['stagesWithUpdates']);
        }

        if (data['lastUpdateCheck'] != null) {
          _lastUpdateCheck = DateTime.parse(data['lastUpdateCheck']);
        }

        reconcileSessions();
        notifyListeners();

        // Check for updates on startup if needed
        await _checkForUpdatesIfNeeded();
      }
    } catch (e) {
      debugPrint("Error loading local data: $e");
    }
  }

  Future<void> _checkForUpdatesIfNeeded() async {
    bool shouldCheck = false;

    if (_stagesWithUpdates.isNotEmpty) {
      // If we already have stored updates, we might want to refresh them
      // but the user's request was specifically about the 6-day period.
      // However, if there are updates, the badge should definitely be there.
      // Let's stick to the 6-day logic for automatic global checks.
    }

    if (_lastUpdateCheck == null) {
      shouldCheck = true;
    } else {
      final difference = DateTime.now().difference(_lastUpdateCheck!);
      if (difference.inDays >= 6) {
        shouldCheck = true;
      }
    }

    if (shouldCheck) {
      await checkForUpdates();
    }
  }

  void selectStage(Stage stage) {
    _viewingSession = null; // Clear viewing session when changing stage

    // 1. SAVE the current students list to the cache of the CURRENT stage BEFORE switching
    if (_currentStage != null) {
      _cachedStudents[_currentStage!.id] = List.from(_students);
    }

    // 2. Switch to the new stage
    _currentStage = stage;
    _loadedFileName = stage.name;
    _currentSessionKey =
        null; // LOCK attendance until a session is selected/started

    // 3. Load from cache if available
    if (_cachedStudents.containsKey(stage.id)) {
      _students = _cachedStudents[stage.id]!;
      reconcileSessions(); // Reconcile and reorder
    } else {
      _students = []; // Empty until synced
    }

    _saveToLocal(); // Persist the selection and the updated cache
    notifyListeners();
  }

  Future<void> syncStage() async {
    if (_currentStage == null) return;

    _isLoading = true;
    notifyListeners();

    try {
      List<Student> cloudStudents = await _excelService.fetchStudentsFromUrl(
        _currentStage!.url,
      );

      // Smart Merge Logic
      // Get current local list (or empty)
      List<Student> localList = _cachedStudents[_currentStage!.id] ?? [];

      List<Student> mergedList = [];

      // Map for fast lookup of local students
      Map<String, Student> localMap = {for (var s in localList) s.name: s};

      // 1. Process Cloud Students (Updates & New)
      for (var cloudStudent in cloudStudents) {
        if (localMap.containsKey(cloudStudent.name)) {
          // Exists locally: Update metadata if needed, KEEP history
          var localStudent = localMap[cloudStudent.name]!;
          mergedList.add(
            Student(
              name: cloudStudent.name, // Name matches
              notes:
                  cloudStudent.notes ??
                  localStudent
                      .notes, // Prefer cloud notes? or merge? Let's take cloud.
              history: localStudent.history, // KEEP HISTORY
              isPresent: localStudent.isPresent, // Keep current status
              isArchived: false, // It is active in cloud
            ),
          );
          // Remove from localMap to track what's left (deleted from cloud)
          localMap.remove(cloudStudent.name);
        } else {
          // New student
          mergedList.add(cloudStudent); // History is empty
        }
      }

      // 2. Process Remaining Local Students (Deleted from Cloud)
      for (var localStudent in localMap.values) {
        // If student has history, keep as archived.
        // If student has NO history, we can safely delete them entirely.
        if (localStudent.history.isNotEmpty) {
          if (!localStudent.isArchived) {
            mergedList.add(
              Student(
                name: localStudent.name,
                notes: localStudent.notes,
                history: localStudent.history,
                isPresent: false,
                isArchived: true,
              ),
            );
          } else {
            mergedList.add(localStudent);
          }
        }
        // else: Student not in cloud AND has no history -> Do not add to mergedList (DELETE)
      }

      _students = mergedList;
      _cachedStudents[_currentStage!.id] = _students; // Update Cache
      _stagesWithUpdates.remove(_currentStage!.id); // Clear update notification
      _loadedFileName = _currentStage!.name;
      reconcileSessions(); // Reconcile new history
      await _saveToLocal();
    } catch (e) {
      debugPrint("Error loading stage: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> syncAllStages() async {
    _isLoading = true;
    notifyListeners();

    try {
      for (var stage in _stages) {
        try {
          List<Student> cloudStudents = await _excelService
              .fetchStudentsFromUrl(stage.url);

          // Smart Merge Logic (same as syncStage)
          List<Student> localList = _cachedStudents[stage.id] ?? [];
          List<Student> mergedList = [];
          Map<String, Student> localMap = {for (var s in localList) s.name: s};

          // 1. Process Cloud Students (Updates & New)
          for (var cloudStudent in cloudStudents) {
            if (localMap.containsKey(cloudStudent.name)) {
              var localStudent = localMap[cloudStudent.name]!;
              mergedList.add(
                Student(
                  name: cloudStudent.name,
                  notes: cloudStudent.notes ?? localStudent.notes,
                  history: localStudent.history,
                  isPresent: localStudent.isPresent,
                  isArchived: false,
                ),
              );
              localMap.remove(cloudStudent.name);
            } else {
              mergedList.add(cloudStudent);
            }
          }

          // 2. Process Remaining Local Students (Deleted from Cloud)
          for (var localStudent in localMap.values) {
            if (localStudent.history.isNotEmpty) {
              if (!localStudent.isArchived) {
                mergedList.add(
                  Student(
                    name: localStudent.name,
                    notes: localStudent.notes,
                    history: localStudent.history,
                    isPresent: false,
                    isArchived: true,
                  ),
                );
              } else {
                mergedList.add(localStudent);
              }
            }
          }

          _cachedStudents[stage.id] = mergedList;
          _stagesWithUpdates.remove(
            stage.id,
          ); // Clear update notification for this stage
        } catch (e) {
          debugPrint("Error syncing stage ${stage.name}: $e");
        }
      }

      // Update current view if a stage is selected
      if (_currentStage != null &&
          _cachedStudents.containsKey(_currentStage!.id)) {
        _students = _cachedStudents[_currentStage!.id]!;
        reconcileSessions(); // Reconcile all stages if selected
      }

      await _saveToLocal();
    } catch (e) {
      debugPrint("Error syncing all stages: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> startNewLecture() async {
    if (_currentStage == null) return;

    if (_currentSessionKey != null) {
      _commitHistory(); // Save current session's attendance before starting new
      await _saveToLocal(); // Await saving the old lecture
    }
    _viewingSession = null; // Exit viewing mode

    // Generate a unique key for this new session
    _currentSessionKey = DateTime.now().toIso8601String();

    // The new lecture number is the count of existing sessions for this stage + 1
    int nextNumber = _getSessionCountForStage(_currentStage!.id) + 1;
    _lectureNumbers[_currentStage!.id] = nextNumber;

    // Store metadata for this session
    _sessions[_currentSessionKey!] = Session(
      key: _currentSessionKey!,
      stageId: _currentStage!.id,
      lectureNumber: nextNumber,
      lectureType: _currentLectureType,
    );

    await _saveToLocal(); // Save the new number and session
    _reorderLectureNumbers(_currentStage!.id); // Ensure strictly sequential

    notifyListeners();
  }

  void markAllPresent() {
    if (_currentStage == null || _currentSessionKey == null) return;
    for (var s in _students) {
      if (!s.isArchived) {
        s.isPresent = true;
      }
    }
    notifyListeners();
  }

  void markAllAbsent() {
    if (_currentStage == null || _currentSessionKey == null) return;
    for (var s in _students) {
      if (!s.isArchived) {
        s.isPresent = false;
      }
    }
    notifyListeners();
  }

  void toggleAttendance(String studentName) {
    if (_currentSessionKey == null) return; // Locked

    int idx = _students.indexWhere((s) => s.name == studentName);
    if (idx != -1) {
      _students[idx].isPresent = !_students[idx].isPresent;
      notifyListeners();
    }
  }

  void reconcileSessions() {
    // 1. Collect all keys that actually have data in history (across ALL stages)
    Set<String> validKeys = {};
    for (var studentList in _cachedStudents.values) {
      for (var s in studentList) {
        validKeys.addAll(s.history.keys);
      }
    }

    // 2. Add current active session to valid list
    if (_currentSessionKey != null) {
      validKeys.add(_currentSessionKey!);
    }

    // 3. Purge sessions from metadata that are NOT in validKeys
    // (Ghost sessions caused by starting a lecture with no students or double-clicks)
    List<String> keysToRemove = _sessions.keys
        .where((key) => !validKeys.contains(key))
        .toList();

    for (var key in keysToRemove) {
      _sessions.remove(key);
    }

    if (_currentStage == null) return;
    String stageId = _currentStage!.id;

    // 4. Ensure metadata exists for every key in the CURRENT stage's history
    Set<String> currentStageKeys = {};
    for (var s in _students) {
      currentStageKeys.addAll(s.history.keys);
    }

    for (var key in currentStageKeys) {
      if (!_sessions.containsKey(key)) {
        // Create basic metadata if missing
        _sessions[key] = Session(
          key: key,
          stageId: stageId,
          lectureNumber: 0, // Placeholder, reorder will fix
          lectureType: _currentLectureType,
        );
      }
    }

    // Always reorder lecture numbers for the current stage to stay consistent
    _reorderLectureNumbers(stageId);
  }

  void _commitHistory() {
    // Only commit if there is an active session or a viewing session.
    // If _currentSessionKey is null, it means no lecture has been started for today/this state.
    if (_currentSessionKey == null) return;

    String key = _currentSessionKey!;
    for (var s in _students) {
      if (!s.isArchived) {
        s.history[key] = s.isPresent;
      }
    }

    // Ensure Session metadata exists
    if (!_sessions.containsKey(key)) {
      // If Stage is null (uploaded file), we can't properly track session metadata in the global map
      // without risk of collisions or loss, but let's at least handle the students history above.
      if (_currentStage == null) return;

      int nextNumber = _getSessionCountForStage(_currentStage!.id) + 1;
      _sessions[key] = Session(
        key: key,
        stageId: _currentStage!.id,
        lectureNumber: nextNumber,
        lectureType: _currentLectureType,
      );
      _reorderLectureNumbers(_currentStage!.id);
    }
  }

  // --- History Management ---

  List<String> getSessionDates() {
    if (_students.isEmpty) return [];
    Set<String> dates = {};
    for (var s in _students) {
      dates.addAll(s.history.keys);
    }
    // Sort dates ascending using DateTime parsing for robustness
    var sortedDates = dates.toList()
      ..sort((a, b) {
        final dtA = DateTime.tryParse(a) ?? DateTime(0);
        final dtB = DateTime.tryParse(b) ?? DateTime(0);
        return dtA.compareTo(dtB);
      });
    return sortedDates;
  }

  void loadSession(String date) {
    _currentSessionKey = date;
    _viewingSession = _sessions[date]; // Set viewing metadata

    // Restore isPresent status for this date from history
    for (var s in _students) {
      if (s.history.containsKey(date)) {
        s.isPresent = s.history[date]!;
      } else {
        s.isPresent = false;
      }
    }

    notifyListeners();
  }

  Future<void> updateSessionDate(String oldDate, String newDate) async {
    if (oldDate == newDate) return;

    String finalKey = newDate;

    // Maintain time component if newDate is only a date (YYYY-MM-DD)
    if (newDate.length <= 10 && oldDate.contains('T')) {
      finalKey = newDate + oldDate.substring(oldDate.indexOf('T'));
    }

    // Handle Collision: If finalKey already exists, add a unique suffix
    if (_sessions.containsKey(finalKey) && finalKey != oldDate) {
      int counter = 1;
      while (_sessions.containsKey("${finalKey}_$counter")) {
        counter++;
      }
      finalKey = "${finalKey}_$counter";
    }

    // 2. Update student histories across ALL stages in the cache
    for (var studentList in _cachedStudents.values) {
      for (var s in studentList) {
        if (s.history.containsKey(oldDate)) {
          bool status = s.history[oldDate]!;
          s.history.remove(oldDate);
          s.history[finalKey] = status;
        }
      }
    }

    // 3. Update session metadata key
    if (_sessions.containsKey(oldDate)) {
      final oldSession = _sessions[oldDate]!;
      _sessions.remove(oldDate);
      _sessions[finalKey] = Session(
        key: finalKey,
        stageId: oldSession.stageId,
        lectureNumber: oldSession.lectureNumber,
        lectureType: oldSession.lectureType,
      );
    }

    // 4. If currently viewing/active this session, update state
    if (_currentSessionKey == oldDate) {
      _currentSessionKey = finalKey;
    }
    if (_viewingSession != null && _viewingSession!.key == oldDate) {
      _viewingSession = _sessions[finalKey];
    }

    await _saveToLocal();
    notifyListeners();
  }

  Future<void> deleteSession(String date) async {
    for (var s in _students) {
      s.history.remove(date);
    }

    // Remove metadata
    _sessions.remove(date);

    // If currently viewing this session, maybe clear it?
    if (_currentSessionKey == date) {
      _currentSessionKey = null;
      _viewingSession = null;
      // Reset isPresent to default (all present) or clear?
      for (var s in _students) {
        s.isPresent = true;
      }
    }

    if (_currentStage != null) {
      _reorderLectureNumbers(_currentStage!.id);
    }

    await _saveToLocal();
    notifyListeners();
  }

  void clearCurrentStage() {
    _currentStage = null;
    _students = [];
    _currentSessionKey = null;
    _viewingSession = null;
    _saveToLocal();
    notifyListeners();
  }

  Future<void> pickExcelFile() async {
    _isLoading = true;
    notifyListeners();

    try {
      // Pick file logic here via service
      // But service returns list of students directly? Or file path?
      // Let's modify service to return list directly.

      // I need to import file_picker here too to get the result if I want file name?
      // Or service can return a custom object with students + filename.
      // For simplicity, let's keep service simple returning logic inside provider? No, keep logic in service.

      // Let's update service to return record: (List<Student>, String filename) or make pickAndParseExcel explicitly return both.
      // For now, let's assume service handles file picking and parsing and returns just students.
      // Wait, I need filename to display logic.

      // Let's modify service to return: Future<Map<String, dynamic>>?
      // Or just handle picking here and pass file to service.
      // Let's stick with service handling picking for now and just return list.
      // But to confirm filename, maybe service should expose filename too.

      List<Student> newStudents = await _excelService.pickAndParseExcel();
      if (newStudents.isNotEmpty) {
        _students = newStudents;
        _loadedFileName =
            "Uploaded File"; // Placeholder if service doesn't return name.
        _currentStage = null; // Reset stage if manual upload
        await _saveToLocal(); // Save after uploading
      }
    } catch (e) {
      debugPrint("Error picking file: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> exportAttendanceReport() async {
    if (_students.isEmpty) return null;
    _isLoading = true;
    notifyListeners();

    try {
      _commitHistory(); // Ensure current session is recorded
      await _saveToLocal(); // Save current state first

      String? filePath = await _excelService.exportReport(
        _students,
        _loadedFileName ?? "attendance",
        lecturerName: _lecturerName,
        academicTitle: _academicTitle,
        stageName: _currentStage?.name,
        subjectName: _currentStage != null
            ? _subjectNames[_currentStage!.id]
            : null,
        currentLectureNumber: currentLectureNumber,
        currentLectureType: _currentLectureType,
        currentSessionKey: _currentSessionKey,
        sessions: _sessions, // Pass database of sessions
      );
      return filePath;
    } catch (e) {
      debugPrint("Error exporting: $e");
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> shareAttendanceReport() async {
    if (_students.isEmpty) return;
    _isLoading = true;
    notifyListeners();

    try {
      _commitHistory(); // Ensure current session is recorded
      await _saveToLocal(); // Save current state first

      await _excelService.shareReport(
        _students,
        _loadedFileName ?? "attendance",
        lecturerName: _lecturerName,
        academicTitle: _academicTitle,
        stageName: _currentStage?.name,
        subjectName: _currentStage != null
            ? _subjectNames[_currentStage!.id]
            : null,
        currentLectureNumber: currentLectureNumber,
        currentLectureType: _currentLectureType,
        currentSessionKey: _currentSessionKey,
        sessions: _sessions, // Pass database of sessions
      );
    } catch (e) {
      debugPrint("Error sharing: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> manualSave() async {
    _isLoading = true;
    notifyListeners();

    _commitHistory(); // Update counters and history
    await _saveToLocal();

    // Simulate a small delay for better UX?
    await Future.delayed(Duration(milliseconds: 500));
    _isLoading = false;
    notifyListeners();
  }

  void _reorderLectureNumbers(String stageId) {
    // Collect all sessions for this stage
    List<Session> stageSessions = _sessions.values
        .where((s) => s.stageId == stageId)
        .toList();

    // Sort by key (DateTime comparison) ascending
    stageSessions.sort((a, b) {
      final dtA = DateTime.tryParse(a.key) ?? DateTime(0);
      final dtB = DateTime.tryParse(b.key) ?? DateTime(0);
      return dtA.compareTo(dtB);
    });

    for (int i = 0; i < stageSessions.length; i++) {
      final oldSess = stageSessions[i];
      _sessions[oldSess.key] = Session(
        key: oldSess.key,
        stageId: oldSess.stageId,
        lectureNumber: i + 1,
        lectureType: oldSess.lectureType,
      );
    }

    // Update the lectureNumbers map to reflect the next number
    _lectureNumbers[stageId] = stageSessions.length;
  }
}
