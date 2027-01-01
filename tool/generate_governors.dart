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
import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:json_annotation/json_annotation.dart';

import 'data_meta.dart';

part 'generate_governors.g.dart';

@JsonSerializable()
class Governor {
  @JsonKey(name: 'first_name')
  String firstName;

  @JsonKey(name: 'last_name')
  String lastName;

  Governor({required this.firstName, required this.lastName});

  factory Governor.fromJson(Map<String, dynamic> json) =>
      _$GovernorFromJson(json);

  Map<String, dynamic> toJson() => _$GovernorToJson(this);
}

String _sectionUrl(int section) =>
    'https://en.wikipedia.org/w/api.php?action=parse&page=List_of_current_United_States_governors&prop=text&section=$section&format=json';

String _cleanCellText(String raw) {
  return raw
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .replaceAll(RegExp(r'\[\d+\]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

String _normalizeRegionName(String raw) {
  if (raw == 'U.S. Virgin Islands' || raw == 'United States Virgin Islands') {
    return 'US Virgin Islands';
  }
  return raw;
}

Future<Map<String, Governor>> _fetchSection(int section) async {
  final url = _sectionUrl(section);
  final response = await http.get(
    Uri.parse(url),
    headers: {
      'User-Agent':
          'uscis_test_app/1.1 (https://github.com/kaladron/uscis_test)',
    },
  );
  if (response.statusCode != 200) {
    throw HttpException(
      'Failed to fetch governors section $section: HTTP ${response.statusCode}',
      uri: Uri.parse(url),
    );
  }

  final payload = jsonDecode(response.body) as Map<String, dynamic>;
  final htmlContent =
      (payload['parse'] as Map<String, dynamic>)['text']['*'] as String;
  final document = html_parser.parse(htmlContent);

  final entries = <String, Governor>{};
  for (final row in document.querySelectorAll('tr')) {
    final cells = row.querySelectorAll('th, td');
    if (cells.length < 3) continue;

    final regionName = _normalizeRegionName(_cleanCellText(cells[0].text));
    if (regionName.isEmpty ||
        regionName == 'State' ||
        regionName == 'Territory') {
      continue;
    }

    final fullName = _cleanCellText(cells[2].text);
    if (fullName.isEmpty) continue;

    final parts = fullName.split(' ');
    if (parts.length < 2) {
      throw StateError(
        'Unexpected governor name format for $regionName: $fullName',
      );
    }

    entries[regionName] = Governor(
      firstName: parts.first,
      lastName: parts.sublist(1).join(' '),
    );
  }

  return entries;
}

void main(List<String> args) async {
  final governors = SplayTreeMap<String, Governor>();
  governors.addAll(await _fetchSection(1));
  governors.addAll(await _fetchSection(2));

  if (governors.length != 55) {
    throw StateError(
      'Expected 55 governors (50 states + 5 territories), parsed ${governors.length}.',
    );
  }

  final outPath = Platform.script
      .resolve('../lib/data/governors.json')
      .toFilePath();
  final encoded = const JsonEncoder.withIndent('  ').convert(governors);
  File(outPath).writeAsStringSync('$encoded\n', flush: true);
  stdout.writeln('Wrote ${governors.length} governors to $outPath');
  writeDataMeta();
}
