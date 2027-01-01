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

import 'package:args/args.dart';

const maxPlayStoreNotesLength = 500;
const playStoreStartMarker = '<!-- play-store-start -->';
const playStoreEndMarker = '<!-- play-store-end -->';

/// Extracts and validates Play Store "What's New" notes from a GitHub Release
/// body (or plain text input).
///
/// If [playStoreStartMarker] is present, only the trimmed text between it and
/// [playStoreEndMarker] is returned; otherwise the full trimmed body is used.
String extractPlayStoreNotes(String rawBody) {
  final normalized = rawBody.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final startIndex = normalized.indexOf(playStoreStartMarker);

  String section;
  if (startIndex != -1) {
    final contentStart = startIndex + playStoreStartMarker.length;
    final endIndex = normalized.indexOf(playStoreEndMarker, contentStart);
    if (endIndex == -1) {
      throw const FormatException(
        'Found $playStoreStartMarker without a closing $playStoreEndMarker '
        'marker after it.',
      );
    }
    section = normalized.substring(contentStart, endIndex).trim();
  } else {
    section = normalized.trim();
  }

  if (section.isEmpty) {
    throw const FormatException(
      'Play Store release notes are empty. Provide concise user-facing text '
      '(up to $maxPlayStoreNotesLength characters).',
    );
  }
  if (section.length > maxPlayStoreNotesLength) {
    throw FormatException(
      'Play Store release notes exceed $maxPlayStoreNotesLength characters '
      '(got ${section.length}). Wrap a shorter summary between '
      '$playStoreStartMarker and $playStoreEndMarker.',
    );
  }
  return '$section\n';
}

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(
      'input',
      abbr: 'i',
      help: 'Path to a release notes file (defaults to stdin).',
    )
    ..addOption(
      'output',
      abbr: 'o',
      help: 'Path to write the validated Play Store release notes file.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Show usage.');

  final ArgResults parsed;
  try {
    parsed = parser.parse(args);
  } on ArgParserException catch (e) {
    stderr.writeln('Error: ${e.message}\n\n${parser.usage}');
    exitCode = 64;
    return;
  }

  if (parsed.flag('help')) {
    stdout.writeln(parser.usage);
    return;
  }

  final inputPath = parsed.option('input');
  final raw = inputPath != null
      ? await File(inputPath).readAsString()
      : await stdin.transform(SystemEncoding().decoder).join();

  final String notes;
  try {
    notes = extractPlayStoreNotes(raw);
  } on FormatException catch (e) {
    stderr.writeln('Error: ${e.message}');
    exitCode = 1;
    return;
  }

  final outputPath = parsed.option('output');
  if (outputPath != null) {
    final file = File(outputPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(notes);
  }

  final charCount = notes.trimRight().length;
  stdout.write(notes);
  stdout.writeln(
    'Validated Play Store notes ($charCount/$maxPlayStoreNotesLength chars).',
  );
}
