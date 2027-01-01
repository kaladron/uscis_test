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

import 'dart:collection';

import 'package:dart_phonetics/dart_phonetics.dart';
import 'package:edit_distance/edit_distance.dart';

final _hasDigit = RegExp(r'\d');
final _alphaWord = RegExp(r'^[a-z]{4,}$');
final _levenshtein = Levenshtein();
final _metaphone = DoubleMetaphone.withMaxLength(8);

bool _isFuzzyEligible(String token) =>
    token.length >= 4 && !_hasDigit.hasMatch(token);

Set<String> _phoneticCodes(String token) {
  final encoding = _metaphone.encode(token)!;
  return {encoding.primary, ...encoding.alternates!}..remove('');
}

bool _isPhoneticMatch(String key, String candidate) {
  if (!_alphaWord.hasMatch(key) || !_alphaWord.hasMatch(candidate)) {
    return false;
  }
  final keyCodes = _phoneticCodes(key);
  final candidateCodes = _phoneticCodes(candidate);
  return keyCodes.any(candidateCodes.contains);
}

class AnswerChain {
  final Map<String, AnswerChain> _next = {};
  bool _okEnd = false;

  @override
  String toString({int indentval = 0}) {
    var output = '';
    if (_okEnd) output += ' END';
    _next.forEach((key, value) {
      output += '\n${' ' * indentval}$key';
      output += value.toString(indentval: indentval + 2);
    });
    return output;
  }

  void add(final List<String> words) {
    if (words.isEmpty) {
      _okEnd = true;
      return;
    }

    var nextChain = _next[words.first];

    if (nextChain == null) {
      nextChain = AnswerChain();
      _next[words.first] = nextChain;
    }

    nextChain.add(words.sublist(1));
  }

  /// Matches the reversed input token list [words] from the end (consuming
  /// matched tokens on success and leaving [words] unchanged on failure).
  ///
  /// Matching runs in strict priority order with backtracking:
  /// 1. Exact token match (`distance == 0`).
  /// 2. Levenshtein distance `1` on non-numeric tokens of length `>= 4`.
  /// 3. Double Metaphone match on alphabetic tokens of length `>= 4` when
  ///    [allowPhonetics] is `true` (proper-name questions only).
  List<String>? match(final List<String> words, {bool allowPhonetics = false}) {
    final matched = _matchFrom(words, words.length, allowPhonetics);
    if (matched == null) return null;
    final (tokens, remaining) = matched;
    words.length = remaining;
    return tokens;
  }

  (List<String>, int)? _matchFrom(
    List<String> words,
    int endIdx,
    bool allowPhonetics,
  ) {
    if (endIdx > 0) {
      final token = words[endIdx - 1];
      final result =
          _tryExact(words, endIdx, token, allowPhonetics) ??
          _tryFuzzy(words, endIdx, token, allowPhonetics) ??
          _tryPhonetic(words, endIdx, token, allowPhonetics);
      if (result != null) return result;
    }
    return _okEnd ? (<String>[], endIdx) : null;
  }

  (List<String>, int)? _tryExact(
    List<String> words,
    int endIdx,
    String token,
    bool allowPhonetics,
  ) {
    final nextChain = _next[token];
    if (nextChain == null) return null;
    final rest = nextChain._matchFrom(words, endIdx - 1, allowPhonetics);
    if (rest == null) return null;
    return ([token, ...rest.$1], rest.$2);
  }

  (List<String>, int)? _tryFuzzy(
    List<String> words,
    int endIdx,
    String token,
    bool allowPhonetics,
  ) {
    if (!_isFuzzyEligible(token)) return null;
    for (final entry in _next.entries) {
      final key = entry.key;
      if (key == token || !_isFuzzyEligible(key)) continue;
      if (_levenshtein.distance(key, token) > 1) continue;
      final rest = entry.value._matchFrom(words, endIdx - 1, allowPhonetics);
      if (rest != null) return ([key, ...rest.$1], rest.$2);
    }
    return null;
  }

  (List<String>, int)? _tryPhonetic(
    List<String> words,
    int endIdx,
    String token,
    bool allowPhonetics,
  ) {
    if (!allowPhonetics) return null;
    for (final entry in _next.entries) {
      final key = entry.key;
      if (key == token || !_isPhoneticMatch(key, token)) continue;
      final rest = entry.value._matchFrom(words, endIdx - 1, allowPhonetics);
      if (rest != null) return ([key, ...rest.$1], rest.$2);
    }
    return null;
  }
}

class MultiQuestionWalker with IterableMixin<List<String>?> {
  final AnswerChain _chain;
  final List<String> _answers;
  final bool _allowPhonetics;

  MultiQuestionWalker(this._chain, this._answers, {bool allowPhonetics = false})
    : _allowPhonetics = allowPhonetics;

  @override
  Iterator<List<String>?> get iterator =>
      _MultiQuestionWalkerIterator(_chain, _answers, _allowPhonetics);
}

class _MultiQuestionWalkerIterator implements Iterator<List<String>?> {
  final AnswerChain _chain;
  final List<String> _answers;
  final bool _allowPhonetics;
  List<String>? _result;

  // Calling reversed.toList() makes a copy of the list.
  _MultiQuestionWalkerIterator(
    this._chain,
    List<String> answers,
    this._allowPhonetics,
  ) : _answers = answers.reversed.toList();

  @override
  List<String>? get current => _result;

  @override
  bool moveNext() {
    if (_answers.isEmpty) return false;
    _result = _chain.match(_answers, allowPhonetics: _allowPhonetics);
    return true;
  }
}
