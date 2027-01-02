// Copyright 2020 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//    https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uscis_test/data/test_version.dart';

class PrefsStorage extends ChangeNotifier {
  static const schemaVersionKey = 'prefsSchemaVersion';
  static const currentSchemaVersion = 1;
  static const defaultLegacyNamespace = '2008';
  static const testVersionKey = 'testVersion';
  static const testVersionPromptPendingKey = 'testVersionPromptPending';
  static const districtPromptEpochKey = 'districtPromptEpoch';
  static const currentRedistrictingEpoch = 1;
  static const defaultNewInstallVersion = TestVersion.v2025;

  static const rightOnceKey = 'rightonce';
  static const rightTwiceKey = 'righttwice';
  static const masteredKey = 'mastered';
  static const workingSetKey = 'workingset';
  static const over65Key = 'over65';
  static const randomizedQuestionsKey = 'randomizedquestions';
  static const districtKey = 'district';
  static const regionKey = 'region';
  static const starredKey = 'starred';

  static const legacyStudyKeys = <String>[
    rightOnceKey,
    rightTwiceKey,
    masteredKey,
    workingSetKey,
    randomizedQuestionsKey,
    starredKey,
  ];

  static const regionRenames = <String, String>{
    'Virgin Islands': 'US Virgin Islands',
  };

  static String namespacedKey(String namespace, String key) =>
      '$namespace.$key';

  late SharedPreferences _prefs;

  int _schemaVersion = 0;
  TestVersion _testVersion = defaultNewInstallVersion;
  bool _needsTestVersionPrompt = false;
  int _districtPromptEpoch = 0;

  late bool _over65Only;
  String? _region;
  String? _district;
  final _starredMap = SplayTreeMap<String, bool>();

  Set<String>? _workingSet;
  List<String>? _randomizedQuestions;
  late Set<String> _rightOnce;
  late Set<String> _rightTwice;
  late Set<String> _mastered;

  int get schemaVersion => _schemaVersion;

  bool get needsTestVersionPrompt => _needsTestVersionPrompt;

  bool get needsDistrictConfirmation =>
      _region != null && _districtPromptEpoch < currentRedistrictingEpoch;

  TestVersion get testVersion => _testVersion;
  set testVersion(final TestVersion value) {
    final promptCleared = _clearPendingTestVersionPrompt();
    if (_testVersion == value) {
      if (promptCleared) notifyListeners();
      return;
    }
    _prefs.setString(testVersionKey, value.storageKey);
    _testVersion = value;
    _loadStudyState();
    notifyListeners();
  }

  void completeTestVersionPrompt(final TestVersion chosen) {
    testVersion = chosen;
  }

  void acknowledgeDistrictPrompt() {
    if (_markDistrictConfirmed()) {
      notifyListeners();
    }
  }

  bool _clearPendingTestVersionPrompt() {
    if (!_needsTestVersionPrompt) return false;
    _needsTestVersionPrompt = false;
    _prefs.setBool(testVersionPromptPendingKey, false);
    return true;
  }

  bool _markDistrictConfirmed() {
    if (_districtPromptEpoch >= currentRedistrictingEpoch) return false;
    _districtPromptEpoch = currentRedistrictingEpoch;
    _prefs.setInt(districtPromptEpochKey, currentRedistrictingEpoch);
    return true;
  }

  String _studyKey(String key) => namespacedKey(_testVersion.storageKey, key);

  bool get over65Only => _over65Only;
  set over65Only(final bool value) {
    _prefs.setBool(over65Key, value);
    _over65Only = value;
    notifyListeners();
  }

  String? get region => _region;
  set region(final String? value) {
    if (value == null) {
      _prefs.remove(regionKey);
    } else {
      _prefs.setString(regionKey, value);
      _markDistrictConfirmed();
    }
    _region = value;
    notifyListeners();
  }

  String? get district => _district;
  set district(final String? value) {
    if (value == null) {
      _prefs.remove(districtKey);
    } else {
      _prefs.setString(districtKey, value);
      _markDistrictConfirmed();
    }
    _district = value;
    notifyListeners();
  }

  Set<String>? get workingSet => _workingSet;
  set workingSet(final Set<String>? input) {
    _workingSet = input == null ? null : Set<String>.from(input);
    _itToPrefs(_workingSet, _studyKey(workingSetKey));
    notifyListeners();
  }

  List<String>? get randomizedQuestions => _randomizedQuestions;
  set randomizedQuestions(final List<String>? input) {
    _randomizedQuestions = input == null ? null : List<String>.from(input);
    _itToPrefs(_randomizedQuestions, _studyKey(randomizedQuestionsKey));
    notifyListeners();
  }

  Set<String> get rightOnce => _rightOnce;
  set rightOnce(final Set<String> input) {
    _rightOnce = Set<String>.from(input);
    _itToPrefs(_rightOnce, _studyKey(rightOnceKey));
    notifyListeners();
  }

  Set<String> get rightTwice => _rightTwice;
  set rightTwice(final Set<String> input) {
    _rightTwice = Set<String>.from(input);
    _itToPrefs(_rightTwice, _studyKey(rightTwiceKey));
    notifyListeners();
  }

  Set<String> get mastered => _mastered;
  set mastered(final Set<String> input) {
    _mastered = Set<String>.from(input);
    _itToPrefs(_mastered, _studyKey(masteredKey));
    notifyListeners();
  }

  void saveStudyState({
    required List<String> randomizedQuestions,
    required Set<String> workingSet,
    required Set<String> rightOnce,
    required Set<String> rightTwice,
    required Set<String> mastered,
    bool notify = true,
  }) {
    _randomizedQuestions = List<String>.from(randomizedQuestions);
    _workingSet = Set<String>.from(workingSet);
    _rightOnce = Set<String>.from(rightOnce);
    _rightTwice = Set<String>.from(rightTwice);
    _mastered = Set<String>.from(mastered);
    _itToPrefs(_randomizedQuestions, _studyKey(randomizedQuestionsKey));
    _itToPrefs(_workingSet, _studyKey(workingSetKey));
    _itToPrefs(_rightOnce, _studyKey(rightOnceKey));
    _itToPrefs(_rightTwice, _studyKey(rightTwiceKey));
    _itToPrefs(_mastered, _studyKey(masteredKey));
    if (notify) notifyListeners();
  }

  // Star Handling
  List<String> get starredList => _starredMap.keys.toList();

  bool isStarred(final String qnum) {
    return _starredMap.containsKey(qnum);
  }

  void toggleStar(final String qnum) {
    var state = !isStarred(qnum);

    if (state) {
      _starredMap[qnum] = true;
    } else {
      _starredMap.remove(qnum);
    }
    _prefs.setStringList(_studyKey(starredKey), _starredMap.keys.toList());
    notifyListeners();
  }

  Future<void> initState() async {
    _prefs = await SharedPreferences.getInstance();
    await _migrateIfNeeded();

    _testVersion =
        TestVersion.fromStorageKey(_readString(testVersionKey)) ??
        defaultNewInstallVersion;
    _needsTestVersionPrompt = _readBool(testVersionPromptPendingKey) ?? false;
    _districtPromptEpoch = _readInt(districtPromptEpochKey) ?? 0;
    _over65Only = _readBool(over65Key) ?? false;
    _region = _readString(regionKey);
    _district = _readString(districtKey);

    _loadStudyState();
  }

  void _loadStudyState() {
    _starredMap.clear();
    final starredList = _readStringList(_studyKey(starredKey)) ?? [];
    for (var i in starredList) {
      _starredMap[i] = true;
    }

    _workingSet = _readStringList(_studyKey(workingSetKey))?.toSet();
    _randomizedQuestions = _readStringList(_studyKey(randomizedQuestionsKey));
    _rightOnce = _readStringList(_studyKey(rightOnceKey))?.toSet() ?? {};
    _rightTwice = _readStringList(_studyKey(rightTwiceKey))?.toSet() ?? {};
    _mastered = _readStringList(_studyKey(masteredKey))?.toSet() ?? {};
  }

  Future<void> _migrateIfNeeded() async {
    final storedVersion = _readInt(schemaVersionKey) ?? 0;
    if (storedVersion >= currentSchemaVersion) {
      _schemaVersion = storedVersion;
      return;
    }
    await _migrateToV1();
  }

  Future<void> _migrateToV1() async {
    final foundLegacyStudyData = await _migrateLegacyStudyKeys();
    if (foundLegacyStudyData && !_prefs.containsKey(testVersionKey)) {
      await _prefs.setString(testVersionKey, TestVersion.v2008.storageKey);
      await _prefs.setBool(testVersionPromptPendingKey, true);
    }

    final currentRegion = _readString(regionKey);
    final renamedRegion = regionRenames[currentRegion];
    if (renamedRegion != null) {
      await _prefs.setString(regionKey, renamedRegion);
    }

    await _prefs.setInt(schemaVersionKey, currentSchemaVersion);
    _schemaVersion = currentSchemaVersion;
  }

  Future<bool> _migrateLegacyStudyKeys() async {
    var foundLegacyStudyData = false;
    for (final key in legacyStudyKeys) {
      final targetKey = namespacedKey(defaultLegacyNamespace, key);
      if (_prefs.containsKey(targetKey)) {
        foundLegacyStudyData = true;
      }
      if (!_prefs.containsKey(key)) continue;
      foundLegacyStudyData = true;
      if (!_prefs.containsKey(targetKey)) {
        final values = _readStringList(key);
        if (values != null) {
          await _prefs.setStringList(targetKey, values);
        }
      }
      await _prefs.remove(key);
    }
    return foundLegacyStudyData;
  }

  int? _readInt(String key) {
    final value = _prefs.get(key);
    return value is int ? value : null;
  }

  bool? _readBool(String key) {
    final value = _prefs.get(key);
    return value is bool ? value : null;
  }

  String? _readString(String key) {
    final value = _prefs.get(key);
    return value is String ? value : null;
  }

  List<String>? _readStringList(String key) {
    final value = _prefs.get(key);
    if (value is List<String>) return List<String>.from(value);
    if (value is List) return value.whereType<String>().toList();
    return null;
  }

  void _itToPrefs(final Iterable<String>? input, final String key) {
    if (input == null) {
      _prefs.remove(key);
      return;
    }
    debugPrint('saving $key${input.map((el) => el).toList()}');
    _prefs.setStringList(key, input.map((el) => el).toList());
  }
}
