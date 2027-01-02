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

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/questionchecker.dart';
import 'package:uscis_test/state/learnlogic.dart';
import 'package:uscis_test/state/prefs.dart';

Future<(PrefsStorage, QuestionStorage)> _initStorage() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = PrefsStorage();
  await prefs.initState();
  prefs.region = 'California';
  prefs.district = '1st';
  final storage = QuestionStorage(prefs)..initState();
  return (prefs, storage);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LearnLogic version switching and progression', () {
    test('keeps 2025 and 2008 progress isolated across switches', () async {
      final (prefs, storage) = await _initStorage();

      // Default is 2025 with 128 questions.
      final logic2025 = LearnLogic.withDeps(prefs, storage, random: Random(42));
      expect(logic2025.isComplete, isFalse);
      final q2025 = logic2025.currentQuestion!;
      final q2025Answer = q2025.answers.first;
      expect(logic2025.checkAnswer(q2025Answer), QuestionStatus.correctOnce);
      expect(prefs.rightOnce, {q2025.number});

      // Switch to 2008 mid-progress; 2008 state starts clean.
      prefs.testVersion = TestVersion.v2008;
      expect(prefs.rightOnce, isEmpty);
      expect(storage.questions.length, 100);

      final logic2008 = LearnLogic.withDeps(prefs, storage, random: Random(7));
      expect(logic2008.progress, 0.0);
      expect(prefs.workingSet!.length, LearnLogic.targetWorkingSetSize);

      // Switch back to 2025; original progress is preserved.
      prefs.testVersion = TestVersion.v2025;
      expect(prefs.rightOnce, {q2025.number});
      expect(storage.questions.length, 128);
    });

    test('supports over65Only on both 2025 and 2008 banks', () async {
      final (prefs, storage) = await _initStorage();
      prefs.over65Only = true;

      final logic2025 = LearnLogic.withDeps(prefs, storage, random: Random(1));
      expect(storage.questions.length, 20);
      expect(logic2025.workingSet.length, LearnLogic.targetWorkingSetSize);

      prefs.testVersion = TestVersion.v2008;
      final logic2008 = LearnLogic.withDeps(prefs, storage, random: Random(2));
      expect(storage.questions.length, 20);
      expect(logic2008.workingSet.length, LearnLogic.targetWorkingSetSize);
    });

    test(
      'tracks mastery progression, cancel reset, and resetProgress',
      () async {
        final (prefs, storage) = await _initStorage();
        prefs.testVersion = TestVersion.v2025;
        // Pin a single-answer question (Q2: "(U.S.) Constitution") into the
        // working set and mark the rest mastered so selection is deterministic.
        final allOther = storage.questions.keys.where((k) => k != '2').toSet();
        prefs.saveStudyState(
          randomizedQuestions: const [],
          workingSet: const {'2'},
          rightOnce: const {},
          rightTwice: const {},
          mastered: allOther,
          notify: false,
        );

        final logic = LearnLogic.withDeps(prefs, storage, random: Random(0));
        expect(logic.currentQuestion!.number, '2');

        expect(logic.checkAnswer('Constitution'), QuestionStatus.correctOnce);
        expect(logic.rightOnce, {'2'});

        // Incorrect answer resets rightOnce streak to zero and cancels checker.
        expect(logic.checkAnswer('wrong answer'), QuestionStatus.incorrect);
        expect(logic.rightOnce, isEmpty);
        expect(logic.checkAnswer('Constitution'), QuestionStatus.cancelled);

        // Clean 3x progression masters the final question and completes.
        logic.nextQuestion();
        expect(logic.checkAnswer('Constitution'), QuestionStatus.correctOnce);
        logic.nextQuestion();
        expect(logic.checkAnswer('Constitution'), QuestionStatus.correctTwice);
        logic.nextQuestion();
        expect(logic.checkAnswer('Constitution'), QuestionStatus.correctThrice);
        expect(logic.mastered, contains('2'));

        logic.nextQuestion();
        expect(logic.isComplete, isTrue);
        expect(logic.progress, 1.0);

        logic.resetProgress();
        expect(logic.isComplete, isFalse);
        expect(logic.mastered, isEmpty);
        expect(logic.workingSet.length, LearnLogic.targetWorkingSetSize);
      },
    );
  });
}
