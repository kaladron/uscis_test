// Copyright 2027 Google LLC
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

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uscis_test/data/test_version.dart';
import 'package:uscis_test/state/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TestVersion helpers', () {
    test('maps storage keys, labels, and unknown values', () {
      expect(TestVersion.v2008.storageKey, '2008');
      expect(TestVersion.v2025.storageKey, '2025');
      expect(TestVersion.v2008.yearLabel, '2008');
      expect(TestVersion.v2025.yearLabel, '2025');
      expect(TestVersion.v2008.displayLabel, '2008 (100 questions)');
      expect(TestVersion.v2025.displayLabel, '2025 (128 questions)');
      expect(TestVersion.fromStorageKey('2008'), TestVersion.v2008);
      expect(TestVersion.fromStorageKey('2025'), TestVersion.v2025);
      expect(TestVersion.fromStorageKey('2099'), isNull);
      expect(TestVersion.fromStorageKey(null), isNull);
    });
  });

  group('PrefsStorage schema migration', () {
    test(
      'fresh install defaults to 2025 without creating empty study keys',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PrefsStorage();
        await prefs.initState();

        final raw = await SharedPreferences.getInstance();
        expect(prefs.schemaVersion, PrefsStorage.currentSchemaVersion);
        expect(raw.getInt(PrefsStorage.schemaVersionKey), 1);
        expect(prefs.testVersion, TestVersion.v2025);
        expect(prefs.needsTestVersionPrompt, isFalse);
        expect(prefs.needsDistrictConfirmation, isFalse);
        expect(raw.containsKey(PrefsStorage.testVersionKey), isFalse);
        for (final key in PrefsStorage.legacyStudyKeys) {
          expect(raw.containsKey(key), isFalse);
          expect(raw.containsKey('2008.$key'), isFalse);
          expect(raw.containsKey('2025.$key'), isFalse);
        }

        expect(prefs.over65Only, isFalse);
        expect(prefs.region, isNull);
        expect(prefs.district, isNull);
        expect(prefs.workingSet, isNull);
        expect(prefs.randomizedQuestions, isNull);
        expect(prefs.rightOnce, isEmpty);
        expect(prefs.rightTwice, isEmpty);
        expect(prefs.mastered, isEmpty);
        expect(prefs.starredList, isEmpty);
      },
    );

    test(
      'migrates legacy keys to 2008.*, selects 2008, and renames Virgin Islands',
      () async {
        SharedPreferences.setMockInitialValues({
          PrefsStorage.rightOnceKey: ['1', '2'],
          PrefsStorage.rightTwiceKey: ['3'],
          PrefsStorage.masteredKey: ['4', '5'],
          PrefsStorage.workingSetKey: ['6', '7'],
          PrefsStorage.randomizedQuestionsKey: ['8', '9'],
          PrefsStorage.starredKey: ['10'],
          PrefsStorage.regionKey: 'Virgin Islands',
          PrefsStorage.districtKey: 'Delegate',
          PrefsStorage.over65Key: true,
        });

        final prefs = PrefsStorage();
        await prefs.initState();

        final raw = await SharedPreferences.getInstance();
        expect(prefs.schemaVersion, 1);
        expect(prefs.testVersion, TestVersion.v2008);
        expect(prefs.needsTestVersionPrompt, isTrue);
        expect(prefs.needsDistrictConfirmation, isTrue);
        expect(raw.getString(PrefsStorage.testVersionKey), '2008');
        expect(raw.getInt(PrefsStorage.schemaVersionKey), 1);
        for (final key in PrefsStorage.legacyStudyKeys) {
          expect(raw.containsKey(key), isFalse, reason: 'Legacy key $key left');
        }

        expect(raw.getStringList('2008.rightonce'), ['1', '2']);
        expect(raw.getStringList('2008.righttwice'), ['3']);
        expect(raw.getStringList('2008.mastered'), ['4', '5']);
        expect(raw.getStringList('2008.workingset'), ['6', '7']);
        expect(raw.getStringList('2008.randomizedquestions'), ['8', '9']);
        expect(raw.getStringList('2008.starred'), ['10']);

        expect(prefs.rightOnce, {'1', '2'});
        expect(prefs.rightTwice, {'3'});
        expect(prefs.mastered, {'4', '5'});
        expect(prefs.workingSet, {'6', '7'});
        expect(prefs.randomizedQuestions, ['8', '9']);
        expect(prefs.starredList, ['10']);
        expect(prefs.region, 'US Virgin Islands');
        expect(prefs.district, 'Delegate');
        expect(prefs.over65Only, isTrue);
      },
    );

    test(
      'migration is idempotent when already at current or newer version',
      () async {
        SharedPreferences.setMockInitialValues({
          PrefsStorage.schemaVersionKey: 1,
          PrefsStorage.testVersionKey: '2008',
          '2008.mastered': ['42'],
          PrefsStorage.masteredKey: ['99'],
          PrefsStorage.regionKey: 'Virgin Islands',
        });

        final prefs = PrefsStorage();
        await prefs.initState();

        expect(prefs.schemaVersion, 1);
        expect(prefs.testVersion, TestVersion.v2008);
        expect(prefs.mastered, {'42'});
        expect(prefs.region, 'Virgin Islands');

        SharedPreferences.setMockInitialValues({
          PrefsStorage.schemaVersionKey: 2,
          PrefsStorage.testVersionKey: 'invalid',
          '2025.mastered': ['7'],
        });
        final newer = PrefsStorage();
        await newer.initState();
        expect(newer.schemaVersion, 2);
        expect(newer.testVersion, TestVersion.v2025);
        expect(newer.mastered, {'7'});
      },
    );

    test(
      'partial migration preserves existing namespaced key and cleans legacy',
      () async {
        SharedPreferences.setMockInitialValues({
          '2008.mastered': ['11'],
          PrefsStorage.masteredKey: ['22'],
          PrefsStorage.rightOnceKey: ['33'],
          PrefsStorage.regionKey: 'California',
        });

        final prefs = PrefsStorage();
        await prefs.initState();

        final raw = await SharedPreferences.getInstance();
        expect(raw.containsKey(PrefsStorage.masteredKey), isFalse);
        expect(raw.containsKey(PrefsStorage.rightOnceKey), isFalse);
        expect(prefs.testVersion, TestVersion.v2008);
        expect(prefs.mastered, {'11'});
        expect(prefs.rightOnce, {'33'});
        expect(prefs.workingSet, isNull);
        expect(prefs.region, 'California');

        // MC/DC: existing testVersion is preserved even when legacy data exists.
        SharedPreferences.setMockInitialValues({
          '2008.mastered': ['11'],
          PrefsStorage.testVersionKey: '2025',
        });
        final keepExplicit = PrefsStorage();
        await keepExplicit.initState();
        expect(keepExplicit.testVersion, TestVersion.v2025);
        expect(keepExplicit.needsTestVersionPrompt, isFalse);
        expect(keepExplicit.mastered, isEmpty);
      },
    );

    test('completes test-version and redistricting prompts cleanly', () async {
      SharedPreferences.setMockInitialValues({
        PrefsStorage.masteredKey: ['1'],
        PrefsStorage.regionKey: 'California',
        PrefsStorage.districtKey: '1st',
      });
      final prefs = PrefsStorage();
      await prefs.initState();

      var notifications = 0;
      prefs.addListener(() => notifications++);

      expect(prefs.needsTestVersionPrompt, isTrue);
      expect(prefs.needsDistrictConfirmation, isTrue);

      // Keeping 2008 clears the pending prompt and notifies once.
      prefs.completeTestVersionPrompt(TestVersion.v2008);
      expect(prefs.needsTestVersionPrompt, isFalse);
      expect(prefs.testVersion, TestVersion.v2008);
      expect(notifications, 1);

      // Re-acknowledging district prompt after it is confirmed is a no-op.
      prefs.acknowledgeDistrictPrompt();
      expect(prefs.needsDistrictConfirmation, isFalse);
      expect(notifications, 2);
      prefs.acknowledgeDistrictPrompt();
      expect(notifications, 2);

      // Updating region/district when prompt is pending marks it confirmed.
      SharedPreferences.setMockInitialValues({
        PrefsStorage.regionKey: 'Oregon',
        PrefsStorage.districtKey: '1st',
      });
      final updated = PrefsStorage();
      await updated.initState();
      expect(updated.needsDistrictConfirmation, isTrue);
      updated.district = '2nd';
      expect(updated.needsDistrictConfirmation, isFalse);

      // Setting a pending prompt and switching version clears it too.
      SharedPreferences.setMockInitialValues({
        PrefsStorage.masteredKey: ['1'],
      });
      final switched = PrefsStorage();
      await switched.initState();
      expect(switched.needsTestVersionPrompt, isTrue);
      switched.testVersion = TestVersion.v2025;
      expect(switched.needsTestVersionPrompt, isFalse);
      expect(switched.testVersion, TestVersion.v2025);
    });

    test(
      'handles corrupt primitive and list values safely during migration',
      () async {
        SharedPreferences.setMockInitialValues({
          PrefsStorage.schemaVersionKey: 'corrupt',
          PrefsStorage.over65Key: 'yes',
          PrefsStorage.regionKey: 123,
          PrefsStorage.districtKey: true,
          PrefsStorage.rightOnceKey: 'not-a-list',
          PrefsStorage.starredKey: ['1', 42, '6'],
        });

        final prefs = PrefsStorage();
        await prefs.initState();

        final raw = await SharedPreferences.getInstance();
        expect(prefs.schemaVersion, 1);
        expect(prefs.testVersion, TestVersion.v2008);
        expect(raw.containsKey(PrefsStorage.rightOnceKey), isFalse);
        expect(raw.containsKey('2008.rightonce'), isFalse);
        expect(raw.containsKey(PrefsStorage.starredKey), isFalse);
        expect(prefs.over65Only, isFalse);
        expect(prefs.region, isNull);
        expect(prefs.district, isNull);
        expect(prefs.rightOnce, isEmpty);
        expect(prefs.starredList, ['1', '6']);
      },
    );
  });

  group('PrefsStorage setters and version isolation', () {
    test(
      'persists namespaced keys under active version and isolates switching',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PrefsStorage();
        await prefs.initState();
        final raw = await SharedPreferences.getInstance();

        var notifications = 0;
        prefs.addListener(() => notifications++);

        expect(prefs.testVersion, TestVersion.v2025);

        // No-op when assigned the current version.
        prefs.testVersion = TestVersion.v2025;
        expect(notifications, 0);
        expect(raw.containsKey(PrefsStorage.testVersionKey), isFalse);

        prefs.over65Only = true;
        expect(prefs.over65Only, isTrue);

        prefs.region = 'Oregon';
        expect(prefs.region, 'Oregon');
        prefs.region = null;
        expect(prefs.region, isNull);

        prefs.district = '1st';
        expect(prefs.district, '1st');
        prefs.district = null;
        expect(prefs.district, isNull);

        prefs.workingSet = {'1', '2'};
        expect(raw.getStringList('2025.workingset'), ['1', '2']);
        prefs.workingSet = null;
        expect(raw.containsKey('2025.workingset'), isFalse);

        prefs.randomizedQuestions = ['3', '4'];
        expect(raw.getStringList('2025.randomizedquestions'), ['3', '4']);
        prefs.randomizedQuestions = null;
        expect(raw.containsKey('2025.randomizedquestions'), isFalse);

        prefs.rightOnce = {'5'};
        prefs.rightTwice = {'6'};
        prefs.mastered = {'7'};
        expect(raw.getStringList('2025.rightonce'), ['5']);
        expect(raw.getStringList('2025.righttwice'), ['6']);
        expect(raw.getStringList('2025.mastered'), ['7']);

        final beforeSilent = notifications;
        prefs.saveStudyState(
          randomizedQuestions: ['10'],
          workingSet: {'11'},
          rightOnce: {'12'},
          rightTwice: {'13'},
          mastered: {'14'},
          notify: false,
        );
        expect(notifications, beforeSilent);
        expect(raw.getStringList('2025.mastered'), ['14']);

        prefs.saveStudyState(
          randomizedQuestions: ['20'],
          workingSet: {'21'},
          rightOnce: {'22'},
          rightTwice: {'23'},
          mastered: {'24'},
          notify: true,
        );
        expect(notifications, beforeSilent + 1);
        expect(raw.getStringList('2025.mastered'), ['24']);

        prefs.toggleStar('9');
        expect(prefs.isStarred('9'), isTrue);
        expect(raw.getStringList('2025.starred'), ['9']);

        // Switching to 2008 isolates all study state and notifies listeners.
        final beforeSwitch = notifications;
        prefs.testVersion = TestVersion.v2008;
        expect(notifications, beforeSwitch + 1);
        expect(raw.getString(PrefsStorage.testVersionKey), '2008');
        expect(prefs.workingSet, isNull);
        expect(prefs.randomizedQuestions, isNull);
        expect(prefs.rightOnce, isEmpty);
        expect(prefs.rightTwice, isEmpty);
        expect(prefs.mastered, isEmpty);
        expect(prefs.starredList, isEmpty);

        prefs.mastered = {'100'};
        prefs.toggleStar('1');
        expect(raw.getStringList('2008.mastered'), ['100']);
        expect(raw.getStringList('2008.starred'), ['1']);

        // Switching back to 2025 restores exact 2025 state untouched.
        prefs.testVersion = TestVersion.v2025;
        expect(prefs.mastered, {'24'});
        expect(prefs.starredList, ['9']);
        prefs.toggleStar('9');
        expect(prefs.isStarred('9'), isFalse);
        expect(raw.getStringList('2025.starred'), isEmpty);
      },
    );
  });
}
