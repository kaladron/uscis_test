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

import 'dart:convert';
import 'dart:io';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:json_annotation/json_annotation.dart';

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

const sourceUrl =
    'https://en.wikipedia.org/w/api.php?action=parse&page=List_of_current_United_States_governors&prop=text&section=1&format=json';

String _cleanCellText(String raw) {
  return raw
      .replaceAll(RegExp(r'\([^)]*\)'), '')
      .replaceAll(RegExp(r'\[\d+\]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

void main(List<String> args) async {
  final response = await http.get(
    Uri.parse(sourceUrl),
    headers: {
      'User-Agent':
          'uscis_test_app/1.1 (https://github.com/kaladron/uscis_test)',
    },
  );
  if (response.statusCode != 200) {
    throw HttpException(
      'Failed to fetch governors: HTTP ${response.statusCode}',
      uri: Uri.parse(sourceUrl),
    );
  }

  final payload = jsonDecode(response.body) as Map<String, dynamic>;
  final htmlContent =
      (payload['parse'] as Map<String, dynamic>)['text']['*'] as String;
  final document = html_parser.parse(htmlContent);

  final states = <String, Governor>{};
  for (final row in document.querySelectorAll('tr')) {
    final cells = row.querySelectorAll('th, td');
    if (cells.length < 3) continue;

    final stateName = _cleanCellText(cells[0].text);
    if (stateName.isEmpty || stateName == 'State') continue;

    final fullName = _cleanCellText(cells[2].text);
    if (fullName.isEmpty) continue;

    final parts = fullName.split(' ');
    if (parts.length < 2) {
      throw StateError(
        'Unexpected governor name format for $stateName: $fullName',
      );
    }

    states[stateName] = Governor(
      firstName: parts.first,
      lastName: parts.sublist(1).join(' '),
    );
  }

  if (states.length != 50) {
    throw StateError('Expected 50 governors, parsed ${states.length}.');
  }

  final outPath = Platform.script
      .resolve('../lib/data/governors.json')
      .toFilePath();
  File(outPath).writeAsStringSync(jsonEncode(states), flush: true);
  stdout.writeln('Wrote ${states.length} governors to $outPath');
}
