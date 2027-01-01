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

import 'package:test/test.dart';
import 'package:uscis_test/matching/answerchain.dart';

void main() {
  group('AnswerChain tests', () {
    test('empty match', () {
      var chain = AnswerChain();
      chain.add([]);
      expect(chain.match([]), []);
    });

    test('simple match and toString', () {
      var chain = AnswerChain();
      chain.add(['foo']);
      chain.add(['foo', 'bar', 'baz']);
      chain.add(['foo', 'bar', 'bar']);
      chain.add(['foo', 'bar', 'quux']);
      chain.add(['foo', 'baz', 'baz']);
      chain.add(['foo', 'quux', 'baz']);

      expect(chain.toString(), contains('END'));
      expect(chain.toString(), contains('quux'));
      expect(chain.match(['foo'].reversed.toList()), ['foo']);
      expect(chain.match(['foo', 'bar', 'quux'].reversed.toList()), [
        'foo',
        'bar',
        'quux',
      ]);

      // With backtracking, ['foo', 'quux'] matches the valid prefix ['foo']
      // and leaves ['quux'], which fails on the next call without mutating.
      final partial = ['foo', 'quux'].reversed.toList();
      expect(chain.match(partial), ['foo']);
      expect(partial, ['quux']);
      expect(chain.match(partial), null);
      expect(partial, ['quux']);

      // Test remaining words
      var remaining = ['foo', 'bar', 'quux', 'ooga', 'booga'].reversed.toList();
      expect(chain.match(remaining), ['foo', 'bar', 'quux']);
      // Remaining words are reversed
      expect(remaining, ['booga', 'ooga']);
    });

    test(
      'allows distance 1 fuzzy match only on non-numeric words >= 4 chars',
      () {
        final chain = AnswerChain()
          ..add(['harbor'])
          ..add(['sox'])
          ..add(['law'])
          ..add(['1787'])
          ..add(['178a'])
          ..add(['american'])
          ..add(['senate']);

        expect(chain.match(['harber']), ['harbor']);
        // Short words (< 4 chars) never fuzzy match.
        expect(chain.match(['sax']), null);
        expect(chain.match(['war']), null);
        // Numbers and alphanumeric tokens never fuzzy match (MC/DC on _hasDigit).
        expect(chain.match(['1786']), null);
        expect(chain.match(['178b']), null);
        expect(chain.match(['6']), null);
        expect((AnswerChain()..add(['6'])).match(['9']), null);
        expect((AnswerChain()..add(['15'])).match(['50']), null);
        // Distance >= 2 never matches.
        expect(chain.match(['african']), null);
        expect(chain.match(['state']), null);
        // Exact key skipped in fuzzy loop when exact subtree fails.
        final numericKey = AnswerChain()..add(['a1234']);
        expect(numericKey.match(['alpha']), null);
      },
    );

    test('prioritizes exact match over earlier fuzzy entry', () {
      final chain = AnswerChain()
        ..add(['hall'])
        ..add(['ball']);

      expect(chain.match(['ball']), ['ball']);
    });

    test('backtracks from failed exact or fuzzy branch', () {
      final chain = AnswerChain()
        ..add(['ball', 'game'])
        ..add(['hall', 'pass']);

      // Exact 'ball' fails on 'pass'; backtracks to fuzzy 'hall' -> 'pass'.
      expect(chain.match(['ball', 'pass'].reversed.toList()), ['hall', 'pass']);

      // Fuzzy 'fall' -> 'ball' fails on 'note'; leaves input intact.
      final miss = ['fall', 'note'].reversed.toList();
      expect(chain.match(miss), null);
      expect(miss, ['note', 'fall']);
    });

    test('uses Double Metaphone only when allowPhonetics is true', () {
      final chain = AnswerChain()
        ..add(['catherine'])
        ..add(['phillips'])
        ..add(['trump'])
        ..add(['1787'])
        ..add(['joe']);

      // Phonetic-only pairs (edit distance >= 2): rejected without flag,
      // accepted with allowPhonetics.
      expect(chain.match(['katheryn']), null);
      expect(chain.match(['katheryn'], allowPhonetics: true), ['catherine']);
      expect(chain.match(['filips']), null);
      expect(chain.match(['filips'], allowPhonetics: true), ['phillips']);
      // Wrong names, numeric tokens, and < 4-char tokens still fail.
      expect(chain.match(['biden'], allowPhonetics: true), null);
      expect(chain.match(['1786'], allowPhonetics: true), null);
      expect(chain.match(['joy'], allowPhonetics: true), null);
      expect(chain.match(['catherine'], allowPhonetics: true), ['catherine']);
      // Non-alpha key rejected by _alphaWord even with valid candidate.
      expect(chain.match(['phil'], allowPhonetics: true), null);

      // Phonetic backtracking across failed first match.
      final twoWord = AnswerChain()
        ..add(['catherine', 'smith'])
        ..add(['katheryn', 'jones']);
      expect(
        twoWord.match(
          ['catherine', 'jones'].reversed.toList(),
          allowPhonetics: true,
        ),
        ['katheryn', 'jones'],
      );
      expect(
        twoWord.match(
          ['catherine', 'brown'].reversed.toList(),
          allowPhonetics: true,
        ),
        null,
      );
    });

    test('test multiquestionwalker', () {
      var chain = AnswerChain();
      chain.add(['foo']);
      chain.add(['foo', 'bar', 'baz']);
      chain.add(['foo', 'bar', 'bar']);
      chain.add(['foo', 'bar', 'quux']);
      chain.add(['foo', 'baz', 'baz']);
      chain.add(['foo', 'quux', 'baz']);

      var walker = MultiQuestionWalker(chain, [
        'foo',
        'foo',
        'bar',
        'baz',
        'foo',
      ]);
      var results = <List<String>?>[];
      for (var answer in walker) {
        results.add(answer);
      }
      expect(results.length, 3);
    });
  });
}
