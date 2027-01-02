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

import 'package:flutter/foundation.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:uscis_test/data/district_sort.dart';
import 'package:uscis_test/data/test_version.dart';
import 'package:uscis_test/state/prefs.dart';

export 'package:uscis_test/data/district_sort.dart';
export 'package:uscis_test/data/test_version.dart';

part 'question.g.dart';

@JsonLiteral('capitals.json', asConst: true)
Map get _capitalsAnswersRaw => _$_capitalsAnswersRawJsonLiteral;

@JsonLiteral('us.json', asConst: true)
Map get _usAnswersRaw => _$_usAnswersRawJsonLiteral;

@JsonLiteral('2008.json', asConst: true)
Map get _answersRaw => _$_answersRawJsonLiteral;

@JsonLiteral('2025.json', asConst: true)
Map get _answers2025Raw => _$_answers2025RawJsonLiteral;

@JsonLiteral('governors.json', asConst: true)
Map<String, Map<String, String>> get _governorsAnswersRaw =>
    _$_governorsAnswersRawJsonLiteral;

@JsonLiteral('representatives.json', asConst: true)
Map<String, List<Map<String, String>>> get _representativesAnswersRaw =>
    _$_representativesAnswersRawJsonLiteral;

@JsonLiteral('senators.json', asConst: true)
Map<String, List<Map<String, String>>> get _senatorsAnswersRaw =>
    _$_senatorsAnswersRawJsonLiteral;

@JsonLiteral('region_overrides.json', asConst: true)
Map get _regionOverridesRaw => _$_regionOverridesRawJsonLiteral;

@JsonLiteral('data_meta.json', asConst: true)
Map<String, String> get _dataMetaRaw => _$_dataMetaRawJsonLiteral;

const _nameSuffixes = <String>{'jr', 'jr.', 'sr', 'sr.', 'ii', 'iii', 'iv'};
const _personUsKeys = <String>{
  'president',
  'vice_president',
  'chief_justice',
  'speaker_house',
};

class QuestionStorage extends ChangeNotifier {
  final PrefsStorage _prefs;

  final Map<String, Question> _questions2008 = {};
  final Map<String, Question> _questions2025 = {};
  final Map<String, UsAnswer> _usAnswers = {};
  final Map<String, String> _capitals = {};
  final Map<String, ElectedPerson> _governors = {};
  final Map<String, List<ElectedPerson>> _senators = {};
  final Map<String, Map<String, ElectedPerson>> _representatives = {};
  final Map<String, RegionOverride> _regionOverrides = {};
  UsAnswer? _vacantRepresentative;

  String get dataDate => _dataMetaRaw['dataDate'] ?? '';

  List<String> get states {
    var states = _capitals.keys.toList();
    states.sort();
    return states;
  }

  List<String> get districts {
    var districts = _representatives[_prefs.region]?.keys.toList() ?? [];
    districts.sort(compareDistricts);
    return districts;
  }

  Map<String, Question> get questions =>
      questionsForVersion(_prefs.testVersion);

  Map<String, Question> questionsForVersion(TestVersion version) {
    final source = version == TestVersion.v2025
        ? _questions2025
        : _questions2008;
    final questions = <String, Question>{};

    source.forEach((number, question) {
      if (_prefs.over65Only == true && !question.over65) return;

      final (answers, extraAnswers) = _resolveAnswers(question);
      questions[number] = Question.fromQuestion(
        question,
        answers,
        extraAnswers,
      );
    });

    return questions;
  }

  (List<String>, List<String>) _resolveAnswers(Question question) {
    switch (question.type) {
      case QuestionType.us:
        return _resolveUsAnswers(question.recordLookup);
      case QuestionType.capital:
        return _resolveCapitalAnswers();
      case QuestionType.senator:
        return _resolveSenatorAnswers();
      case QuestionType.representative:
        return _resolveRepresentativeAnswers();
      case QuestionType.governor:
        return _resolveGovernorAnswers();
      default:
        return (question.answers, question.extraAnswers);
    }
  }

  (List<String>, List<String>) _resolveUsAnswers(String? recordLookup) {
    final answer = _usAnswers[recordLookup];
    return (answer?.answers ?? [], answer?.extraAnswers ?? []);
  }

  (List<String>, List<String>) _resolveCapitalAnswers() {
    final override = _regionOverrides[_prefs.region]?.capital;
    if (override != null) {
      return (override.answers, override.extraAnswers);
    }
    return ([_capitals[_prefs.region] ?? ''], const []);
  }

  (List<String>, List<String>) _resolveGovernorAnswers() {
    final override = _regionOverrides[_prefs.region]?.governor;
    if (override != null) {
      return (override.answers, override.extraAnswers);
    }
    return (_governors[_prefs.region]?.answers ?? const [''], const []);
  }

  (List<String>, List<String>) _resolveSenatorAnswers() {
    final region = _prefs.region;
    final override = _regionOverrides[region]?.senator;
    if (override != null) {
      return (override.answers, override.extraAnswers);
    }
    final answers = <String>[];
    for (final senator in _senators[region] ?? const []) {
      answers.addAll(senator.answers);
    }
    return (answers, const []);
  }

  (List<String>, List<String>) _resolveRepresentativeAnswers() {
    final region = _prefs.region;
    final rep = _representatives[region]?[_prefs.district];
    if (rep == null) return (const [''], const []);
    if (rep.isVacant) {
      final vacant = _vacantRepresentative;
      return (vacant?.answers ?? const [], vacant?.extraAnswers ?? const []);
    }
    final extraAnswers =
        _regionOverrides[region]?.representativeExtraAnswers ?? const [];
    return (rep.answers, extraAnswers);
  }

  List<Question> get starredQuestions {
    final resolvedQuestions = questions;
    var starredQuestions = <Question>[];
    for (var questionId in _prefs.starredList) {
      final question = resolvedQuestions[questionId];
      if (question != null) {
        starredQuestions.add(question);
      }
    }
    return starredQuestions;
  }

  QuestionStorage(this._prefs) {
    _prefs.addListener(notifyListeners);
  }

  @override
  void dispose() {
    _prefs.removeListener(notifyListeners);
    super.dispose();
  }

  bool isStarred(final String qnum) => _prefs.isStarred(qnum);

  void toggleStar(final String qnum) {
    _prefs.toggleStar(qnum);
    notifyListeners();
  }

  void initState() {
    _usAnswers.clear();
    _usAnswersRaw.forEach((key, value) {
      _usAnswers[key] = UsAnswer.fromJson(key, value);
    });

    _questions2008.clear();
    _answersRaw.forEach((key, value) {
      _questions2008[key] = Question.fromJson(key, value);
    });

    _questions2025.clear();
    _answers2025Raw.forEach((key, value) {
      _questions2025[key] = Question.fromJson(key, value);
    });

    _capitals.clear();
    _capitalsAnswersRaw.forEach((key, value) {
      _capitals[key] = value;
    });

    _governors.clear();
    _governorsAnswersRaw.forEach((key, value) {
      _governors[key] = ElectedPerson.fromJson(value);
    });

    _representatives.clear();
    _representativesAnswersRaw.forEach((key, value) {
      _representatives[key] ??= {};
      for (var districtrep in value) {
        _representatives[key]![districtrep['district']!] =
            ElectedPerson.fromJson(districtrep);
      }
    });

    _senators.clear();
    _senatorsAnswersRaw.forEach((key, value) {
      _senators[key] ??= [];
      for (var senator in value) {
        _senators[key]!.add(ElectedPerson.fromJson(senator));
      }
    });

    _vacantRepresentative = UsAnswer.fromJson(
      'vacant_representative',
      _regionOverridesRaw['vacant_representative'],
    );
    _regionOverrides.clear();
    final regions = _regionOverridesRaw['regions'] as Map;
    regions.forEach((key, value) {
      _regionOverrides[key] = RegionOverride.fromJson(value);
    });
  }
}

@immutable
class RegionOverride {
  final UsAnswer? capital;
  final UsAnswer? governor;
  final UsAnswer? senator;
  final List<String> representativeExtraAnswers;

  factory RegionOverride.fromJson(Map<String, dynamic> record) {
    final capital = record['capital'];
    final governor = record['governor'];
    final senator = record['senator'];
    return RegionOverride._(
      capital == null ? null : UsAnswer.fromJson('capital', capital),
      governor == null ? null : UsAnswer.fromJson('governor', governor),
      senator == null ? null : UsAnswer.fromJson('senator', senator),
      record['representative_extra_answers']?.cast<String>() ?? const [],
    );
  }

  const RegionOverride._(
    this.capital,
    this.governor,
    this.senator,
    this.representativeExtraAnswers,
  );
}

@immutable
class UsAnswer {
  final String key;
  final List<String> answers;
  final List<String> extraAnswers;

  UsAnswer.fromJson(this.key, Map<String, dynamic> record)
    : answers = record['answers'].cast<String>(),
      extraAnswers = record['extra_answers']?.cast<String>() ?? [];
}

@immutable
class ElectedPerson {
  final String firstName;
  final String lastName;

  bool get isVacant => firstName.isEmpty && lastName.isEmpty;

  List<String> get answers {
    if (isVacant) {
      return const [];
    }
    final strippedParts = lastName.split(' ');
    while (strippedParts.length > 1 &&
        _nameSuffixes.contains(strippedParts.last.toLowerCase())) {
      strippedParts.removeLast();
    }
    final baseLast = strippedParts.join(' ');
    final candidates = <String>{
      '$firstName $lastName',
      if (baseLast != lastName) '$firstName $baseLast',
      lastName,
      if (baseLast != lastName) baseLast,
      if (strippedParts.length > 1) strippedParts.last,
    };
    return candidates.toList();
  }

  ElectedPerson.fromJson(Map<String, dynamic> record)
    : firstName = record['first_name'],
      lastName = record['last_name'];

  @override
  String toString() {
    debugPrint('$firstName $lastName');
    return super.toString();
  }
}

enum QuestionType { none, capital, governor, representative, senator, us }

/// The Answer set includes:
///  * The official answers in the book.
///  * "alternative phrasing of the correct answer"
///    see: https://www.uscis.gov/sites/default/files/document/guides/Test_Scoring_Guidelines.pdf
///  * Answers with the bits in parens filtered out.
///
/// There is no guide to alternative phrasings, but it's used to convert words
/// into numbers, allow "fourth of July" in addition to "July 4", etc.
///
/// These are split into these groups so that only the official answers
/// are ever shown to the user.  That is what they should be studying from.
@immutable
class Question {
  final String number;
  final String question;
  final List<String> answers;
  final List<String> extraAnswers;
  final bool over65;
  final int mustAnswer;
  final bool onlyExtraAnswers;
  final QuestionType type;
  final String? recordLookup;

  final _stripParens = RegExp(r'\([^)]*\)');

  bool get isProperNameQuestion =>
      type == QuestionType.governor ||
      type == QuestionType.senator ||
      type == QuestionType.representative ||
      (type == QuestionType.us && _personUsKeys.contains(recordLookup));

  factory Question.fromJson(String number, Map<String, dynamic> record) {
    var type = QuestionType.none;

    String? recordLookup;
    if (record.containsKey('us_answer')) {
      type = QuestionType.us;
      recordLookup = record['us_answer'];
    }

    String? outsideRecord = record['outside_record'];

    switch (outsideRecord) {
      case 'capital':
        type = QuestionType.capital;
        break;
      case 'representative':
        type = QuestionType.representative;
        break;
      case 'senator':
        type = QuestionType.senator;
        break;
      case 'governor':
        type = QuestionType.governor;
        break;
    }

    return Question._(
      number,
      record['question'],
      record['answers'].cast<String>(),
      record['extra_answers']?.cast<String>() ?? <String>[],
      record['over65'] ?? false,
      record['must_answer'] ?? 1,
      record['only_extra_answers'] ?? false,
      type,
      recordLookup,
    );
  }

  Question._(
    this.number,
    this.question,
    this.answers,
    this.extraAnswers,
    this.over65,
    this.mustAnswer,
    this.onlyExtraAnswers,
    this.type,
    this.recordLookup,
  );

  factory Question.fromQuestion(
    Question orig,
    List<String> answers,
    List<String> extraAnswers,
  ) {
    return Question._(
      orig.number,
      orig.question,
      answers,
      extraAnswers,
      orig.over65,
      orig.mustAnswer,
      orig.onlyExtraAnswers,
      orig.type,
      orig.recordLookup,
    );
  }

  List<String> get allAnswers {
    var strippedAnswers = <String>[];
    var strippedExtraAnswers = <String>[];

    for (var answer in answers) {
      if (answer.contains('(')) {
        var strippedAnswer = answer.replaceAll(_stripParens, '');
        strippedAnswers.add(strippedAnswer);
      }
    }

    for (var answer in extraAnswers) {
      if (answer.contains('(')) {
        var strippedAnswer = answer.replaceAll(_stripParens, '');
        strippedExtraAnswers.add(strippedAnswer);
      }
    }

    return [
      if (!onlyExtraAnswers) ...answers,
      if (extraAnswers.isNotEmpty) ...extraAnswers,
      if (!onlyExtraAnswers)
        if (strippedAnswers.isNotEmpty) ...strippedAnswers,
      if (strippedExtraAnswers.isNotEmpty) ...strippedExtraAnswers,
    ];
  }
}
