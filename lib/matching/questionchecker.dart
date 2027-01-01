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

import 'package:flutter/foundation.dart';
import 'package:stemmer/stemmer.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/answerchain.dart';
import 'package:uscis_test/matching/number_normalizer.dart';
import 'package:uscis_test/matching/stemmer/stopwords.dart';

const _hesitations = <String>{'um', 'uh', 'uhm'};

enum QuestionStatus {
  cancelled,
  correctOnce,
  correctTwice,
  correctThrice,
  incorrect,
  moreNeeded,
}

final _digitPattern = RegExp(r'\d');

class QuestionChecker {
  final Question _question;

  final _answerChain = AnswerChain();
  bool _hasNumericAnswer = false;

  QuestionChecker(this._question) {
    for (var answer in _question.allAnswers) {
      var keyTokens = getTokens(answer);
      if (keyTokens.any(_digitPattern.hasMatch)) {
        _hasNumericAnswer = true;
      }
      _answerChain.add(keyTokens);
    }
  }

  final _stemmer = SnowballStemmer();

  final List<List<String>> _rightAnswers = [];

  bool cancelled = false;

  // I don't love reinitializing this per question.
  final _stripPunctuation = RegExp(r"[^\w\s']+");
  final _splitTokens = RegExp(r'[ -]');

  QuestionStatus checkAnswer(final String origAnswer) {
    var answerTokens = getTokens(origAnswer);
    // print('Key: ${answerTokens.toString()}');
    // print('Answer: $_answers');

    var walker = MultiQuestionWalker(
      _answerChain,
      answerTokens,
      allowPhonetics: _question.isProperNameQuestion,
    );

    for (var answer in walker) {
      if (answer == null) {
        return QuestionStatus.incorrect;
      }

      // Check if we've seen the answer before
      // (Lists are never equal so contains doesn't work here)
      if (_rightAnswers.any((rightAnswer) => listEquals(rightAnswer, answer))) {
        continue;
      }

      // Add the answer to the seen set
      _rightAnswers.add(answer);
    }

    // Check if there's more needed to complete
    if (_rightAnswers.length < _question.mustAnswer) {
      return QuestionStatus.moreNeeded;
    }

    // Check if we've been cancelled (view answer or similar selected)
    if (cancelled) return QuestionStatus.cancelled;

    // Return correct
    return QuestionStatus.correctOnce;
  }

  /// Grades a speech transcript, checking [alternates] only for non-numeric
  /// answers and skipping any alternate containing digits so numbers and dates
  /// are always graded strictly against the top-1 [primary] transcript.
  QuestionStatus checkTranscript(
    final String primary, {
    List<String> alternates = const [],
  }) {
    final savedCount = _rightAnswers.length;
    final primaryStatus = checkAnswer(primary);
    if (primaryStatus != QuestionStatus.incorrect || _hasNumericAnswer) {
      return primaryStatus;
    }

    _rightAnswers.length = savedCount;
    return _tryAlternates(primary, alternates, savedCount);
  }

  QuestionStatus _tryAlternates(
    String primary,
    List<String> alternates,
    int savedCount,
  ) {
    for (final alt in alternates) {
      if (_shouldSkipAlternate(alt, primary)) continue;
      final status = checkAnswer(alt);
      if (status != QuestionStatus.incorrect) return status;
      _rightAnswers.length = savedCount;
    }
    return QuestionStatus.incorrect;
  }

  bool _shouldSkipAlternate(String alt, String primary) =>
      alt.isEmpty ||
      alt == primary ||
      getTokens(alt).any(_digitPattern.hasMatch);

  List<String> getTokens(final String input) {
    // Treat hyphenated words as two words for matching.
    final cleaned = <String>[];
    for (final raw in input.split(_splitTokens)) {
      final token = _cleanToken(raw);
      if (token != null) cleaned.add(token);
    }

    final normalized = normalizeNumberTokens(cleaned);
    final tokens = <String>[];
    for (final token in normalized) {
      if (_hesitations.contains(token) || stopWords.contains(token)) continue;
      tokens.add(_stemmer.stem(token));
    }
    return tokens;
  }

  String? _cleanToken(String token) {
    // Apostrophes are corrected inside the stemmer, but it doesn't match
    // stopwords.  This way we catch didn't vs didn’t
    // TODO(jeffbailey): This seems like a bug that should be reporting to NLTK.
    token = token
        .replaceAll('\u2019', '\x27')
        .replaceAll('\u2018', '\x27')
        .replaceAll('\u201B', '\x27');

    // Strip punctuation and lowercase.
    token = token.replaceAll(_stripPunctuation, '').toLowerCase();
    return token.isEmpty ? null : token;
  }
}
