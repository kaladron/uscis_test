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

import 'dart:io';

import 'package:test/test.dart';

const _listingDir = 'android/app/src/main/play/listings/en-US';
const _maxTitleLength = 30;
const _maxShortDescriptionLength = 80;
const _maxFullDescriptionLength = 4000;

String _readTrimmed(String filename) {
  final file = File('$_listingDir/$filename');
  expect(file.existsSync(), isTrue, reason: 'Missing ${file.path}');
  return file.readAsStringSync().trim();
}

void main() {
  group('Play Store en-US listing metadata', () {
    test('title is non-empty and within 30 characters', () {
      final title = _readTrimmed('title.txt');
      expect(title, isNotEmpty);
      expect(title.length, lessThanOrEqualTo(_maxTitleLength));
    });

    test('short description is non-empty and within 80 characters', () {
      final shortDesc = _readTrimmed('short-description.txt');
      expect(shortDesc, isNotEmpty);
      expect(shortDesc.length, lessThanOrEqualTo(_maxShortDescriptionLength));
    });

    test('full description meets limits, disclaimer, and source links', () {
      final fullDesc = _readTrimmed('full-description.txt');
      expect(fullDesc, isNotEmpty);
      expect(fullDesc.length, lessThanOrEqualTo(_maxFullDescriptionLength));
      expect(fullDesc.toLowerCase(), contains('not affiliated with'));
      expect(fullDesc, contains('uscis.gov'));
      expect(fullDesc, contains('clerk.house.gov'));
      expect(fullDesc, contains('senate.gov'));
    });
  });
}
