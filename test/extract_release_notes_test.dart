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

import '../tool/extract_release_notes.dart';

void main() {
  group('extractPlayStoreNotes', () {
    test('returns trimmed plain body and normalizes CRLF/CR line endings', () {
      const raw = '  Line one.\r\nLine two.\rLine three.  \r\n';
      expect(extractPlayStoreNotes(raw), 'Line one.\nLine two.\nLine three.\n');
    });

    test('extracts delimited Play Store section from longer release body', () {
      final preamble = List.filled(40, 'Detailed contributor note.').join(' ');
      final raw = [
        '## Highlights',
        preamble,
        '',
        playStoreStartMarker,
        'Added data freshness banner and problem reporting.',
        playStoreEndMarker,
        '',
        '## Technical Changes',
        preamble,
      ].join('\n');

      expect(
        extractPlayStoreNotes(raw),
        'Added data freshness banner and problem reporting.\n',
      );
    });

    test('accepts exact 500-character limit and rejects 501 characters', () {
      final exact = 'a' * maxPlayStoreNotesLength;
      expect(extractPlayStoreNotes(exact), '$exact\n');

      final tooLong = 'a' * (maxPlayStoreNotesLength + 1);
      expect(
        () => extractPlayStoreNotes(tooLong),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('501'),
          ),
        ),
      );
    });

    test('rejects empty or whitespace-only body and empty marked section', () {
      expect(() => extractPlayStoreNotes(''), throwsA(isA<FormatException>()));
      expect(
        () => extractPlayStoreNotes('   \n\t\r\n  '),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => extractPlayStoreNotes(
          '$playStoreStartMarker\n   \n$playStoreEndMarker',
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects missing or misordered end marker', () {
      expect(
        () => extractPlayStoreNotes('$playStoreStartMarker\nSummary text.'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => extractPlayStoreNotes(
          '$playStoreEndMarker\nSummary text.\n$playStoreStartMarker',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
