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

const _units = <String, int>{
  'zero': 0,
  'one': 1,
  'two': 2,
  'three': 3,
  'four': 4,
  'five': 5,
  'six': 6,
  'seven': 7,
  'eight': 8,
  'nine': 9,
};

const _teens = <String, int>{
  'ten': 10,
  'eleven': 11,
  'twelve': 12,
  'thirteen': 13,
  'fourteen': 14,
  'fifteen': 15,
  'sixteen': 16,
  'seventeen': 17,
  'eighteen': 18,
  'nineteen': 19,
};

const _tens = <String, int>{
  'twenty': 20,
  'thirty': 30,
  'forty': 40,
  'fifty': 50,
  'sixty': 60,
  'seventy': 70,
  'eighty': 80,
  'ninety': 90,
};

const _ordinals = <String, int>{
  'first': 1,
  'second': 2,
  'third': 3,
  'fourth': 4,
  'fifth': 5,
  'sixth': 6,
  'seventh': 7,
  'eighth': 8,
  'ninth': 9,
  'tenth': 10,
  'eleventh': 11,
  'twelfth': 12,
  'thirteenth': 13,
  'fourteenth': 14,
  'fifteenth': 15,
  'sixteenth': 16,
  'seventeenth': 17,
  'eighteenth': 18,
  'nineteenth': 19,
  'twentieth': 20,
  'thirtieth': 30,
  'fortieth': 40,
  'fiftieth': 50,
  'sixtieth': 60,
  'seventieth': 70,
  'eightieth': 80,
  'ninetieth': 90,
};

const _romanNumerals = <String, String>{
  'ii': '2',
  'iii': '3',
  'iv': '4',
  'vi': '6',
  'vii': '7',
  'viii': '8',
  'ix': '9',
};

final _digitOrdinalPattern = RegExp(r'^(\d+)(?:st|nd|rd|th)$');

/// Normalizes speech-recognition number formatting equivalents to canonical
/// digits on lowercased, punctuation-stripped, split tokens.
List<String> normalizeNumberTokens(List<String> tokens) {
  final out = <String>[];
  var i = 0;

  while (i < tokens.length) {
    final prev = i == 0 ? null : tokens[i - 1];
    final single = _normalizeSingleToken(tokens[i], prev);
    if (single != null) {
      out.add(single);
      i++;
      continue;
    }

    final parsed = _tryParseYear(tokens, i) ?? _tryParseNumber(tokens, i);
    if (parsed != null) {
      final (value, nextIndex) = parsed;
      out.add(value.toString());
      i = nextIndex;
      continue;
    }

    out.add(tokens[i]);
    i++;
  }

  return out;
}

String? _normalizeSingleToken(String token, String? prev) {
  if (token == 'i' && prev == 'war') return '1';
  final roman = _romanNumerals[token];
  if (roman != null) return roman;
  final ordinalMatch = _digitOrdinalPattern.firstMatch(token);
  if (ordinalMatch != null) return ordinalMatch.group(1);
  return null;
}

(int, int)? _tryParseYear(List<String> tokens, int start) {
  if (start + 1 >= tokens.length) return null;
  final prefix = _teens[tokens[start]];
  if (prefix == null || prefix < 11) return null;

  final ohYear = _tryParseOhYear(prefix, tokens, start + 1);
  if (ohYear != null) return ohYear;

  final tail = _tryParseTwoDigit(tokens, start + 1);
  if (tail == null) return null;
  final (suffix, nextIndex) = tail;
  if (suffix < 10) return null;
  return (prefix * 100 + suffix, nextIndex);
}

(int, int)? _tryParseOhYear(int prefix, List<String> tokens, int index) {
  final marker = tokens[index];
  if (marker != 'oh' && marker != 'o') return null;
  if (index + 1 >= tokens.length) return null;
  final unit = _units[tokens[index + 1]];
  if (unit == null || unit == 0) return null;
  return (prefix * 100 + unit, index + 2);
}

(int, int)? _tryParseTwoDigit(List<String> tokens, int index) {
  final token = tokens[index];
  final ten = _tens[token];
  if (ten != null) {
    if (index + 1 < tokens.length) {
      final next = tokens[index + 1];
      final unit = _units[next] ?? _unitOrdinal(next);
      if (unit != null && unit > 0) {
        return (ten + unit, index + 2);
      }
    }
    return (ten, index + 1);
  }

  final simple = _units[token] ?? _teens[token] ?? _ordinals[token];
  if (simple == null) return null;
  return (simple, index + 1);
}

int? _unitOrdinal(String token) {
  final value = _ordinals[token];
  if (value == null || value > 9) return null;
  return value;
}

(int, int)? _tryParseNumber(List<String> tokens, int start) {
  final first = _tryParseTwoDigit(tokens, start);
  if (first == null) return null;
  var (value, index) = first;

  if (index < tokens.length && tokens[index] == 'hundred') {
    value *= 100;
    index++;
  }
  if (index < tokens.length && tokens[index] == 'thousand') {
    value *= 1000;
    index++;
  }

  return _consumeScaleRemainder(tokens, value, index);
}

(int, int) _consumeScaleRemainder(
  List<String> tokens,
  int baseValue,
  int index,
) {
  if (baseValue < 100 || baseValue % 100 != 0) return (baseValue, index);

  var nextIndex = index;
  if (nextIndex < tokens.length && tokens[nextIndex] == 'and') {
    nextIndex++;
  }
  if (nextIndex >= tokens.length) return (baseValue, index);

  final tail = _tryParseTwoDigit(tokens, nextIndex);
  if (tail == null) return (baseValue, index);
  final (remainder, endIndex) = tail;
  return (baseValue + remainder, endIndex);
}
