// Copyright 2021 Google LLC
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

import 'dart:convert';

import 'package:test/test.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/questionchecker.dart';

void main() {
  group('Question Checker', () {
    const contents = '''{
      "19": {
          "question": "We elect a U.S. Senator for how many years?",
          "answers": [
              "six (6)"
          ],
          "extra_answers": [
              "6 (years)"
          ]
      },
      "61": {
          "question": "Why did the colonists fight the British?",
          "answers": [
              "because of high taxes (taxation without representation)",
              "because the British army stayed in their houses (boarding, quartering)",
              "because they didn’t have self-government"
          ]
      },
        "95": {
        "question": "Where is the Statue of Liberty?",
        "answers": [
            "New York (Harbor)",
            "Liberty Island",
            "[Also acceptable are New Jersey, near New York City, and on the Hudson (River).]"
        ],
        "extra_answers": [
            "New Jersey",
            "near New York City",
            "on the Hudson (River)"
        ],
        "over65": true
    }}''';

    final Map<String, dynamic> data = jsonDecode(contents);

    final questions = <String, Question>{};
    data.forEach((key, value) {
      questions[key] = Question.fromJson(key, value);
    });

    test('Test without parens', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('new york'), QuestionStatus.correctOnce);
    });

    test('Test with parens', () {
      final checker = QuestionChecker(questions['95']!);
      expect(
        checker.checkAnswer('new york harbor'),
        QuestionStatus.correctOnce,
      );
    });

    test('Test second answer', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('liberty island'), QuestionStatus.correctOnce);
    });

    test('Test extra answer', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('new jersey'), QuestionStatus.correctOnce);
    });

    test('Test extra answer without parens', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('on the hudson'), QuestionStatus.correctOnce);
    });

    test('Test extra answer with parens', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('hudson river'), QuestionStatus.correctOnce);
    });

    test('Test answer with hyphen', () {
      final checker = QuestionChecker(questions['61']!);
      expect(
        checker.checkAnswer("because they didn't have self-government"),
        QuestionStatus.correctOnce,
      );
    });
    test('Test wrong answer', () {
      final checker = QuestionChecker(questions['95']!);
      expect(checker.checkAnswer('san fransisco'), QuestionStatus.incorrect);
    });
    test('Test fuzzy answer on word >= 4 chars', () {
      final checker = QuestionChecker(questions['95']!);
      expect(
        checker.checkAnswer('new york harber'),
        QuestionStatus.correctOnce,
      );
    });

    test('rejects fuzzy corruption of short number word', () {
      final checker = QuestionChecker(questions['19']!);
      expect(checker.checkAnswer('sex'), QuestionStatus.incorrect);
    });

    test('strips pure verbal hesitations only, never preambles', () {
      expect(
        QuestionChecker(questions['95']!).checkAnswer('um new york'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(questions['95']!).checkAnswer('uh liberty island'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(questions['19']!).checkAnswer('uhm 6'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(questions['95']!).checkAnswer('I think new york'),
        QuestionStatus.incorrect,
      );
      expect(
        QuestionChecker(
          questions['95']!,
        ).checkAnswer('the answer is liberty island'),
        QuestionStatus.incorrect,
      );
    });

    test('preserves negations and rejects factually inverted answers', () {
      final q61 = QuestionChecker(questions['61']!);
      expect(
        q61.checkAnswer('because they had self-government'),
        QuestionStatus.incorrect,
      );

      final q12 = Question.fromJson('12', {
        'question': 'What is the "rule of law"?',
        'answers': ['No one is above the law.'],
      });
      expect(
        QuestionChecker(q12).checkAnswer('No one is above the law'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q12).checkAnswer('one is above the law'),
        QuestionStatus.incorrect,
      );

      final q43Dc = Question.fromJson('43', {
        'question': 'Who is the Governor of your state now?',
        'answers': ['D.C. does not have a Governor'],
      });
      expect(
        QuestionChecker(q43Dc).checkAnswer('D.C. does not have a Governor'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q43Dc).checkAnswer('D.C. has a Governor'),
        QuestionStatus.incorrect,
      );
    });

    test('strips parentheticals non-greedily on multi-paren answers', () {
      final q48 = Question.fromJson('48', {
        'question': 'Age to vote?',
        'answers': ['Citizens eighteen (18) and older (can vote).'],
      });
      expect(
        QuestionChecker(q48).checkAnswer('Citizens 18 and older'),
        QuestionStatus.correctOnce,
      );

      final q53 = Question.fromJson('53', {
        'question': 'Promise?',
        'answers': ['serve (do important work for) the nation (if needed)'],
      });
      expect(
        QuestionChecker(q53).checkAnswer('serve the nation'),
        QuestionStatus.correctOnce,
      );

      final q57 = Question.fromJson('57', {
        'question': 'Selective Service?',
        'answers': ['between eighteen (18) and twenty-six (26)'],
      });
      expect(
        QuestionChecker(q57).checkAnswer('between 18 and 26'),
        QuestionStatus.correctOnce,
      );
    });

    test('matches canonical number, year, ordinal, and Roman equivalents', () {
      final q7 = Question.fromJson('7', {
        'question': 'How many amendments?',
        'answers': ['twenty-seven (27)'],
      });
      expect(QuestionChecker(q7).checkAnswer('27'), QuestionStatus.correctOnce);

      final q21 = Question.fromJson('21', {
        'question': 'Voting members?',
        'answers': ['four hundred thirty-five (435)'],
      });
      expect(
        QuestionChecker(q21).checkAnswer('435'),
        QuestionStatus.correctOnce,
      );

      final q66 = Question.fromJson('66', {
        'question': 'When was the Constitution written?',
        'answers': ['1787'],
      });
      expect(
        QuestionChecker(q66).checkAnswer('seventeen eighty-seven'),
        QuestionStatus.correctOnce,
      );

      final q99 = Question.fromJson('99', {
        'question': 'When is Independence Day?',
        'answers': ['July 4'],
      });
      expect(
        QuestionChecker(q99).checkAnswer('July fourth'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q99).checkAnswer('July 4th'),
        QuestionStatus.correctOnce,
      );

      final q78 = Question.fromJson('78', {
        'question': 'Wars in the 1900s?',
        'answers': ['World War I', 'World War II'],
      });
      expect(
        QuestionChecker(q78).checkAnswer('World War 1'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q78).checkAnswer('World War one'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q78).checkAnswer('World War 2'),
        QuestionStatus.correctOnce,
      );
      expect(
        QuestionChecker(q78).checkAnswer('World War two'),
        QuestionStatus.correctOnce,
      );
    });

    test('returns cancelled when checker.cancelled is true', () {
      final checker = QuestionChecker(questions['95']!)..cancelled = true;
      expect(checker.checkAnswer('liberty island'), QuestionStatus.cancelled);
    });

    test('enforces strict guards on numbers and concepts', () {
      expect(
        QuestionChecker(questions['19']!).checkAnswer('9'),
        QuestionStatus.incorrect,
      );
      final q66 = Question.fromJson('66', {
        'question': 'When was the Constitution written?',
        'answers': ['1787'],
      });
      expect(
        QuestionChecker(q66).checkAnswer('1786'),
        QuestionStatus.incorrect,
      );

      final concept = Question.fromJson('10', {
        'question': 'Concept?',
        'answers': ['American Senate'],
      });
      expect(
        QuestionChecker(concept).checkAnswer('African Senate'),
        QuestionStatus.incorrect,
      );
      expect(
        QuestionChecker(concept).checkAnswer('American State'),
        QuestionStatus.incorrect,
      );
    });

    test(
      'enables phonetic matching only on proper-name official questions',
      () {
        final nonName = Question.fromJson('1', {
          'question': 'Document?',
          'answers': ['Phillips'],
        });
        expect(nonName.isProperNameQuestion, isFalse);
        expect(
          QuestionChecker(nonName).checkAnswer('Filips'),
          QuestionStatus.incorrect,
        );

        final gov = Question.fromJson('43', {
          'question': 'Who is the Governor?',
          'outside_record': 'governor',
          'answers': ['Catherine Phillips'],
        });
        expect(gov.isProperNameQuestion, isTrue);
        expect(
          QuestionChecker(gov).checkAnswer('Katheryn Filips'),
          QuestionStatus.correctOnce,
        );
        expect(
          QuestionChecker(gov).checkAnswer('Michelle Grisham'),
          QuestionStatus.incorrect,
        );

        final president = Question.fromJson('28', {
          'question': 'Who is the President?',
          'us_answer': 'president',
          'answers': ['Donald Trump'],
        });
        final justices = Question.fromJson('39', {
          'question': 'How many justices?',
          'us_answer': 'number_justices',
          'answers': ['nine (9)'],
        });
        final senator = Question.fromJson('20', {
          'question': 'Senator?',
          'outside_record': 'senator',
          'answers': ['Jane Doe'],
        });
        final rep = Question.fromJson('23', {
          'question': 'Representative?',
          'outside_record': 'representative',
          'answers': ['Jane Doe'],
        });
        expect(president.isProperNameQuestion, isTrue);
        expect(justices.isProperNameQuestion, isFalse);
        expect(senator.isProperNameQuestion, isTrue);
        expect(rep.isProperNameQuestion, isTrue);
      },
    );

    test('checkTranscript uses alternates for words only, never numbers', () {
      // Primary match returns immediately without needing alternates.
      expect(
        QuestionChecker(
          questions['95']!,
        ).checkTranscript('new york', alternates: ['wrong']),
        QuestionStatus.correctOnce,
      );

      // Word question recovers from non-numeric alternate while skipping
      // empty, duplicate, and digit-bearing alternates.
      expect(
        QuestionChecker(questions['95']!).checkTranscript(
          'totally wrong',
          alternates: ['', 'totally wrong', '1787', 'liberty island'],
        ),
        QuestionStatus.correctOnce,
      );

      // Multi-answer rollback: failing alternate does not pollute seen answers.
      final multi = Question.fromJson('9', {
        'question': 'Two rights?',
        'answers': ['life', 'liberty'],
        'must_answer': 2,
      });
      final multiChecker = QuestionChecker(multi);
      expect(
        multiChecker.checkTranscript(
          'life wrong',
          alternates: ['life bad', 'life liberty'],
        ),
        QuestionStatus.correctOnce,
      );

      // All alternates fail -> incorrect.
      expect(
        QuestionChecker(
          questions['95']!,
        ).checkTranscript('wrong', alternates: ['also wrong']),
        QuestionStatus.incorrect,
      );

      // Numeric/date answers NEVER use alternates.
      expect(
        QuestionChecker(
          questions['19']!,
        ).checkTranscript('nine', alternates: ['six', '6']),
        QuestionStatus.incorrect,
      );
      final q66 = Question.fromJson('66', {
        'question': 'When was the Constitution written?',
        'answers': ['1787'],
      });
      expect(
        QuestionChecker(q66).checkTranscript(
          '1786',
          alternates: ['1787', 'seventeen eighty-seven'],
        ),
        QuestionStatus.incorrect,
      );
      final q99 = Question.fromJson('99', {
        'question': 'When is Independence Day?',
        'answers': ['July 4'],
      });
      expect(
        QuestionChecker(
          q99,
        ).checkTranscript('July 5', alternates: ['July 4', 'July fourth']),
        QuestionStatus.incorrect,
      );
    });
  });
}
