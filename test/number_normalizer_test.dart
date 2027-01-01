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

import 'package:test/test.dart';
import 'package:uscis_test/matching/number_normalizer.dart';

void main() {
  group('normalizeNumberTokens', () {
    test('normalizes cardinals, compounds, hundreds, and thousands', () {
      expect(normalizeNumberTokens(['six']), ['6']);
      expect(normalizeNumberTokens(['zero']), ['0']);
      expect(normalizeNumberTokens(['twelve']), ['12']);
      expect(normalizeNumberTokens(['twenty']), ['20']);
      expect(normalizeNumberTokens(['twenty', 'seven']), ['27']);
      expect(normalizeNumberTokens(['one', 'hundred']), ['100']);
      expect(normalizeNumberTokens(['four', 'hundred', 'thirty', 'five']), [
        '435',
      ]);
      expect(
        normalizeNumberTokens(['four', 'hundred', 'and', 'thirty', 'five']),
        ['435'],
      );
      expect(normalizeNumberTokens(['two', 'thousand', 'and', 'one']), [
        '2001',
      ]);
      expect(normalizeNumberTokens(['two', 'thousand', 'years']), [
        '2000',
        'years',
      ]);
      expect(normalizeNumberTokens(['one', 'hundred']), ['100']);
      expect(normalizeNumberTokens(['one', 'hundred', 'and']), ['100', 'and']);
      expect(normalizeNumberTokens(['one', 'hundred', 'and', 'foo']), [
        '100',
        'and',
        'foo',
      ]);
    });

    test('keeps separate numbers joined by and distinct', () {
      expect(normalizeNumberTokens(['between', 'eighteen', 'and', 'twenty']), [
        'between',
        '18',
        'and',
        '20',
      ]);
      expect(
        normalizeNumberTokens(['between', 'eighteen', 'and', 'twenty', 'six']),
        ['between', '18', 'and', '26'],
      );
    });

    test('normalizes spoken four-digit years including oh/o markers', () {
      expect(normalizeNumberTokens(['seventeen', 'seventy', 'six']), ['1776']);
      expect(normalizeNumberTokens(['seventeen', 'eighty', 'seven']), ['1787']);
      expect(normalizeNumberTokens(['eighteen', 'twelve']), ['1812']);
      expect(normalizeNumberTokens(['nineteen', 'twenty']), ['1920']);
      expect(normalizeNumberTokens(['eighteen', 'oh', 'three']), ['1803']);
      expect(normalizeNumberTokens(['eighteen', 'o', 'three']), ['1803']);

      // MC/DC: non-year edge cases (prefix < 11, trailing oh, non-unit, zero).
      expect(normalizeNumberTokens(['ten', 'twenty']), ['10', '20']);
      expect(normalizeNumberTokens(['eighteen', 'oh']), ['18', 'oh']);
      expect(normalizeNumberTokens(['eighteen', 'oh', 'foo']), [
        '18',
        'oh',
        'foo',
      ]);
      expect(normalizeNumberTokens(['eighteen', 'oh', 'zero']), [
        '18',
        'oh',
        '0',
      ]);
      expect(normalizeNumberTokens(['eighteen', 'foo']), ['18', 'foo']);
      expect(normalizeNumberTokens(['eighteen', 'six']), ['18', '6']);
    });

    test('normalizes digit and word ordinals', () {
      expect(normalizeNumberTokens(['1st']), ['1']);
      expect(normalizeNumberTokens(['4th']), ['4']);
      expect(normalizeNumberTokens(['15th']), ['15']);
      expect(normalizeNumberTokens(['21st']), ['21']);
      expect(normalizeNumberTokens(['first']), ['1']);
      expect(normalizeNumberTokens(['fourth']), ['4']);
      expect(normalizeNumberTokens(['fifteenth']), ['15']);
      expect(normalizeNumberTokens(['twentieth']), ['20']);
      expect(normalizeNumberTokens(['twenty', 'first']), ['21']);
      expect(normalizeNumberTokens(['twenty', 'tenth']), ['20', '10']);
      expect(normalizeNumberTokens(['twenty', 'zero']), ['20', '0']);
    });

    test('normalizes Roman numerals without touching pronoun I', () {
      expect(normalizeNumberTokens(['world', 'war', 'i']), [
        'world',
        'war',
        '1',
      ]);
      expect(normalizeNumberTokens(['world', 'war', 'ii']), [
        'world',
        'war',
        '2',
      ]);
      expect(normalizeNumberTokens(['iii']), ['3']);
      expect(normalizeNumberTokens(['iv']), ['4']);
      expect(normalizeNumberTokens(['i', 'think']), ['i', 'think']);
      expect(normalizeNumberTokens(['war', 'think']), ['war', 'think']);
    });
  });
}
