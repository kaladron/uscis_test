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
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/questionchecker.dart';
import 'package:uscis_test/state/prefs.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Data integrity', () {
    late PrefsStorage prefs;
    late QuestionStorage storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = PrefsStorage();
      await prefs.initState();
      storage = QuestionStorage(prefs);
      storage.initState();
    });

    test('loads dataDate metadata in YYYY-MM-DD format', () {
      expect(storage.dataDate, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });

    test('defaults to 2025 bank with 128 questions and 20 over-65 items', () {
      expect(prefs.testVersion, TestVersion.v2025);
      expect(storage.questions.length, 128);

      prefs.over65Only = true;
      expect(storage.questions.length, 20);
    });

    test('2008 bank loads 100 questions with 20 over-65 questions', () {
      prefs.testVersion = TestVersion.v2008;
      expect(storage.questions.length, 100);

      prefs.over65Only = true;
      expect(storage.questions.length, 20);
    });

    test('has expected capitals including spelling fixes', () {
      prefs.testVersion = TestVersion.v2008;
      prefs.region = 'Montana';
      expect(storage.questions['44']?.answers, ['Helena']);

      prefs.region = 'North Dakota';
      expect(storage.questions['44']?.answers, ['Bismarck']);
    });

    test('has updated national officials', () {
      prefs.testVersion = TestVersion.v2008;
      final questions = storage.questions;
      expect(questions['28']?.answers, contains('Donald J. Trump'));
      expect(questions['29']?.answers, contains('JD Vance'));
      expect(questions['39']?.answers, contains('nine (9)'));
      expect(questions['40']?.answers, contains('John Roberts'));
      expect(questions['46']?.answers, contains('Republican (Party)'));
      expect(questions['47']?.answers, contains('Mike Johnson'));
    });

    test(
      'all 56 regions and every district resolve non-empty official answers',
      () {
        prefs.testVersion = TestVersion.v2008;
        expect(storage.districts, isEmpty);
        expect(storage.states.length, 56);

        for (final region in storage.states) {
          prefs.region = region;
          final districts = storage.districts;
          expect(
            districts,
            isNotEmpty,
            reason: 'Missing districts for $region',
          );

          for (final district in districts) {
            prefs.district = district;
            final questions = storage.questions;
            for (final qid in ['20', '23', '43', '44']) {
              final answers = questions[qid]?.answers ?? [];
              expect(
                answers.isNotEmpty && answers.first.isNotEmpty,
                isTrue,
                reason: 'Missing Q$qid for $region ($district)',
              );
              for (final answer in answers) {
                expect(
                  answer.contains('Ã'),
                  isFalse,
                  reason:
                      'UTF-8 mojibake in Q$qid for $region ($district): $answer',
                );
              }
            }
          }
        }
      },
    );

    test('District of Columbia resolves official USCIS non-state answers', () {
      prefs.testVersion = TestVersion.v2008;
      prefs.region = 'District of Columbia';
      prefs.district = 'Delegate';
      final questions = storage.questions;

      expect(questions['44']?.answers, [
        'D.C. is not a state and does not have a capital',
      ]);
      expect(
        questions['44']?.extraAnswers,
        containsAll(['not a state', 'no capital']),
      );
      expect(
        QuestionChecker(questions['44']!).checkAnswer(
          'District of Columbia is not a state and does not have a capital',
        ),
        QuestionStatus.correctOnce,
      );

      expect(questions['43']?.answers, ['D.C. does not have a Governor']);
      expect(
        QuestionChecker(
          questions['43']!,
        ).checkAnswer('D.C. does not have a Governor'),
        QuestionStatus.correctOnce,
      );

      expect(questions['20']?.answers, ['D.C. has no U.S. Senators']);
      expect(
        QuestionChecker(
          questions['20']!,
        ).checkAnswer('D.C. has no U.S. Senators'),
        QuestionStatus.correctOnce,
      );

      expect(questions['23']?.answers, contains('Eleanor Norton'));
      expect(
        QuestionChecker(questions['23']!).checkAnswer('Norton'),
        QuestionStatus.correctOnce,
      );
      expect(
        questions['23']?.extraAnswers,
        contains('no voting representatives'),
      );
    });

    test(
      'all 5 territories resolve governor, capital, delegate, and no senators',
      () {
        prefs.testVersion = TestVersion.v2008;
        final expected = <String, (String, String, String)>{
          'American Samoa': (
            'Pago Pago',
            'Pula Nikolao Pula',
            'Aumua Amata Radewagen',
          ),
          'Guam': ('Hagåtña', 'Lou Leon Guerrero', 'James Moylan'),
          'Northern Mariana Islands': (
            'Saipan',
            'David M. Apatang',
            'Kimberlyn King-Hinds',
          ),
          'Puerto Rico': (
            'San Juan',
            'Jenniffer González-Colón',
            'Pablo Hernández',
          ),
          'US Virgin Islands': (
            'Charlotte Amalie',
            'Albert Bryan Jr.',
            'Stacey Plaskett',
          ),
        };

        for (final entry in expected.entries) {
          final region = entry.key;
          final (capital, governor, delegate) = entry.value;
          prefs.region = region;
          prefs.district = storage.districts.single;
          final questions = storage.questions;

          expect(questions['44']?.answers, [capital], reason: region);
          expect(questions['43']?.answers, contains(governor), reason: region);
          expect(questions['23']?.answers, contains(delegate), reason: region);
          expect(questions['20']?.answers, [
            '$region has no U.S. Senators',
          ], reason: region);
          expect(
            QuestionChecker(
              questions['20']!,
            ).checkAnswer('$region has no U.S. Senators'),
            QuestionStatus.correctOnce,
            reason: region,
          );
        }

        // Suffix stripping: "Albert Bryan Jr." accepts "Bryan" and rejects "Jr."
        prefs.region = 'US Virgin Islands';
        final gov = storage.questions['43']!;
        expect(gov.answers, contains('Bryan'));
        expect(gov.answers, isNot(contains('Jr.')));
        expect(
          QuestionChecker(gov).checkAnswer('Bryan'),
          QuestionStatus.correctOnce,
        );
        expect(
          QuestionChecker(gov).checkAnswer('Jr.'),
          QuestionStatus.incorrect,
        );
      },
    );

    test('vacant House seats accept natural answers and reject wrong names', () {
      prefs.testVersion = TestVersion.v2008;
      prefs.region = 'California';
      prefs.district = '34th';
      final rep = storage.questions['23']!;

      expect(rep.answers.single, contains('vacant'));
      expect(
        rep.extraAnswers,
        containsAll(['vacant', 'no one', 'there is none']),
      );
      // Note: 'no' / 'not' stopword handling is preserved separately in matcher tests.
      expect(
        QuestionChecker(rep).checkAnswer('vacant'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(rep).checkAnswer('nobody'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(rep).checkAnswer('none'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(rep).checkAnswer('John Smith'),
        QuestionStatus.incorrect,
      );
    });

    test('starredQuestions filters safely when over65Only is toggled', () {
      prefs.testVersion = TestVersion.v2008;
      // Question 1 is not over65; question 6 is over65.
      expect(storage.questions['1']?.over65, isFalse);
      expect(storage.questions['6']?.over65, isTrue);

      storage.toggleStar('1');
      storage.toggleStar('6');
      expect(storage.starredQuestions.map((q) => q.number), ['1', '6']);

      prefs.over65Only = true;
      expect(storage.starredQuestions.map((q) => q.number), ['6']);
    });

    test('ElectedPerson.toString and Question.allAnswers cover edge cases', () {
      final person = ElectedPerson.fromJson({
        'first_name': 'Jane',
        'last_name': 'Doe',
      });
      expect(person.toString(), isNotEmpty);

      final extraOnly = Question.fromJson('99', {
        'question': 'Sample?',
        'answers': ['Official (note)'],
        'extra_answers': ['Alt (hint)'],
        'only_extra_answers': true,
      });
      expect(extraOnly.allAnswers, ['Alt (hint)', 'Alt ']);
    });

    test('2025 bank loads 128 contiguous questions and 20 over-65 items', () {
      final all = storage.questionsForVersion(TestVersion.v2025);
      expect(all.length, 128);
      for (var i = 1; i <= 128; i++) {
        expect(all.containsKey('$i'), isTrue, reason: 'Missing 2025 Q$i');
        expect(all['$i']!.question.endsWith('*'), isFalse);
      }

      prefs.over65Only = true;
      final over65 = storage.questionsForVersion(TestVersion.v2025);
      expect(over65.length, 20);
      expect(over65.keys.toList(), [
        '2',
        '7',
        '12',
        '20',
        '30',
        '36',
        '38',
        '39',
        '44',
        '52',
        '61',
        '66',
        '74',
        '78',
        '86',
        '94',
        '113',
        '115',
        '121',
        '126',
      ]);
    });

    test('2025 dynamic national officials resolve with proper-name flag', () {
      final questions = storage.questionsForVersion(TestVersion.v2025);
      expect(questions['30']?.answers, contains('Mike Johnson'));
      expect(questions['38']?.answers, contains('Donald J. Trump'));
      expect(questions['39']?.answers, contains('JD Vance'));
      expect(questions['57']?.answers, contains('John Roberts'));

      for (final qid in ['30', '38', '39', '57']) {
        expect(
          questions[qid]!.isProperNameQuestion,
          isTrue,
          reason: 'Expected proper-name flag on 2025 Q$qid',
        );
      }
      expect(questions['53']?.answers, ['Nine (9)']);
      expect(questions['53']?.isProperNameQuestion, isFalse);
    });

    test('2025 bank resolves all 56 regions, districts, D.C., territories, '
        'and vacant seats', () {
      for (final region in storage.states) {
        prefs.region = region;
        for (final district in storage.districts) {
          prefs.district = district;
          final questions = storage.questionsForVersion(TestVersion.v2025);
          for (final qid in ['23', '29', '61', '62']) {
            final answers = questions[qid]?.answers ?? [];
            expect(
              answers.isNotEmpty && answers.first.isNotEmpty,
              isTrue,
              reason: 'Missing 2025 Q$qid for $region ($district)',
            );
            for (final answer in answers) {
              expect(
                answer.contains('Ã'),
                isFalse,
                reason: 'UTF-8 mojibake in 2025 Q$qid for $region: $answer',
              );
            }
          }
        }
      }

      prefs.region = 'District of Columbia';
      prefs.district = 'Delegate';
      final dc = storage.questionsForVersion(TestVersion.v2025);
      expect(dc['23']?.answers, ['D.C. has no U.S. Senators']);
      expect(dc['61']?.answers, ['D.C. does not have a Governor']);
      expect(dc['62']?.answers, [
        'D.C. is not a state and does not have a capital',
      ]);

      prefs.region = 'California';
      prefs.district = '34th';
      final vacantRep = storage.questionsForVersion(TestVersion.v2025)['29']!;
      expect(
        QuestionChecker(vacantRep).checkAnswer('vacant'),
        QuestionStatus.correctOnce,
      );
    });

    test('2025 multi-answer and edge-case questions grade strictly', () {
      final questions = storage.questionsForVersion(TestVersion.v2025);

      expect(questions['10']?.mustAnswer, 2);
      expect(questions['19']?.mustAnswer, 2);
      expect(questions['48']?.mustAnswer, 2);
      expect(questions['65']?.mustAnswer, 3);
      expect(questions['67']?.mustAnswer, 2);
      expect(questions['69']?.mustAnswer, 2);
      expect(questions['81']?.mustAnswer, 5);
      expect(questions['126']?.mustAnswer, 3);

      // Q16 accepts three branches in any order.
      final q16 = questions['16']!;
      expect(
        QuestionChecker(
          q16,
        ).checkAnswer('Judicial, executive, and legislative'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q16).checkAnswer('The courts, Congress, and president'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q16).checkAnswer('Executive and judicial'),
        QuestionStatus.incorrect,
      );

      // Q19 requires both parts of Congress.
      final q19 = questions['19']!;
      expect(
        QuestionChecker(q19).checkAnswer('Senate'),
        QuestionStatus.moreNeeded,
      );
      expect(
        QuestionChecker(q19).checkAnswer('Senate and House'),
        QuestionStatus.correctOnce,
      );

      // Q48 deduplicates Attorney General and accepts both War and Defense.
      final q48 = questions['48']!;
      expect(q48.answers.where((a) => a == 'Attorney General').length, 1);
      expect(
        QuestionChecker(
          q48,
        ).checkAnswer('Secretary of War, Secretary of State'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(
          q48,
        ).checkAnswer('Secretary of Defense, Attorney General'),
        QuestionStatus.correctOnce,
      );

      // Q93 accepts both Antietam and Sharpsburg separately.
      final q93 = questions['93']!;
      expect(
        QuestionChecker(q93).checkAnswer('Battle of Antietam'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q93).checkAnswer('Sharpsburg'),
        QuestionStatus.correctOnce,
      );

      // Q117 lists 25 official tribes without the bia.gov footer line.
      final q117 = questions['117']!;
      expect(q117.answers.length, 25);
      expect(q117.answers.any((a) => a.contains('bia.gov')), isFalse);
    });

    test('compareDistricts sorts numerically with deterministic ties', () {
      final unsorted = ['10th', '2nd', '1st', '20th', '19th', '9th'];
      unsorted.sort(compareDistricts);
      expect(unsorted, ['1st', '2nd', '9th', '10th', '19th', '20th']);

      expect(compareDistricts('1st', '1st A'), lessThan(0));
      expect(compareDistricts('1st', '1st'), 0);

      expect(compareDistricts('1st', 'At Large'), lessThan(0));
      expect(compareDistricts('At Large', '1st'), greaterThan(0));

      expect(compareDistricts('At Large', 'Delegate'), lessThan(0));
    });

    test('QuestionStorage.districts returns natural numeric order', () {
      prefs.region = 'California';
      final ca = storage.districts;
      expect(ca.first, '1st');
      expect(ca[1], '2nd');
      expect(ca[8], '9th');
      expect(ca[9], '10th');
      expect(ca[18], '19th');
      expect(ca[19], '20th');
      expect(ca.last, '52nd');

      for (final region in storage.states) {
        prefs.region = region;
        final actual = storage.districts;
        final expected = [...actual]..sort(compareDistricts);
        expect(actual, expected, reason: region);
      }
    });
  });
}
