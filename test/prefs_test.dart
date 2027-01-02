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
import 'package:uscis_test/state/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PrefsStorage schema migration', () {
    test(
      'fresh install sets schema version without creating empty study keys',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PrefsStorage();
        await prefs.initState();

        final raw = await SharedPreferences.getInstance();
        expect(prefs.schemaVersion, PrefsStorage.currentSchemaVersion);
        expect(raw.getInt(PrefsStorage.schemaVersionKey), 1);
        for (final key in PrefsStorage.legacyStudyKeys) {
          expect(raw.containsKey(key), isFalse);
          expect(raw.containsKey('2008.$key'), isFalse);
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
      'migrates all legacy keys to 2008.* and renames Virgin Islands',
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
          '2008.mastered': ['42'],
          PrefsStorage.masteredKey: ['99'],
          PrefsStorage.regionKey: 'Virgin Islands',
        });

        final prefs = PrefsStorage();
        await prefs.initState();

        expect(prefs.schemaVersion, 1);
        expect(prefs.mastered, {'42'});
        expect(prefs.region, 'Virgin Islands');

        SharedPreferences.setMockInitialValues({
          PrefsStorage.schemaVersionKey: 2,
          '2008.mastered': ['7'],
        });
        final newer = PrefsStorage();
        await newer.initState();
        expect(newer.schemaVersion, 2);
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
        expect(prefs.mastered, {'11'});
        expect(prefs.rightOnce, {'33'});
        expect(prefs.workingSet, isNull);
        expect(prefs.region, 'California');
      },
    );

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

  group('PrefsStorage setters and notifications', () {
    test(
      'persists namespaced keys, nullable fields, and notify flags',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = PrefsStorage();
        await prefs.initState();
        final raw = await SharedPreferences.getInstance();

        var notifications = 0;
        prefs.addListener(() => notifications++);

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
        expect(raw.getStringList('2008.workingset'), ['1', '2']);
        prefs.workingSet = null;
        expect(raw.containsKey('2008.workingset'), isFalse);

        prefs.randomizedQuestions = ['3', '4'];
        expect(raw.getStringList('2008.randomizedquestions'), ['3', '4']);
        prefs.randomizedQuestions = null;
        expect(raw.containsKey('2008.randomizedquestions'), isFalse);

        prefs.rightOnce = {'5'};
        prefs.rightTwice = {'6'};
        prefs.mastered = {'7'};
        expect(raw.getStringList('2008.rightonce'), ['5']);
        expect(raw.getStringList('2008.righttwice'), ['6']);
        expect(raw.getStringList('2008.mastered'), ['7']);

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
        expect(raw.getStringList('2008.mastered'), ['14']);

        prefs.saveStudyState(
          randomizedQuestions: ['20'],
          workingSet: {'21'},
          rightOnce: {'22'},
          rightTwice: {'23'},
          mastered: {'24'},
          notify: true,
        );
        expect(notifications, beforeSilent + 1);
        expect(raw.getStringList('2008.mastered'), ['24']);

        prefs.toggleStar('9');
        expect(prefs.isStarred('9'), isTrue);
        expect(raw.getStringList('2008.starred'), ['9']);
        prefs.toggleStar('9');
        expect(prefs.isStarred('9'), isFalse);
        expect(raw.getStringList('2008.starred'), isEmpty);
      },
    );
  });
}
