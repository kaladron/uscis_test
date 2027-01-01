// Copyright 2020 Google LLC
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

import 'package:json_annotation/json_annotation.dart';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import 'package:args/args.dart';

part 'generate_senators.g.dart';

@JsonSerializable()
class Senator {
  @JsonKey(name: 'first_name')
  String firstName;

  @JsonKey(name: 'last_name')
  String lastName;

  Senator({required this.firstName, required this.lastName});

  factory Senator.fromJson(Map<String, dynamic> json) =>
      _$SenatorFromJson(json);

  Map<String, dynamic> toJson() => _$SenatorToJson(this);
}

var statesList = <String, String>{
  'AL': 'Alabama',
  'AK': 'Alaska',
  'AZ': 'Arizona',
  'AR': 'Arkansas',
  'CA': 'California',
  'CO': 'Colorado',
  'CT': 'Connecticut',
  'DE': 'Delaware',
  'FL': 'Florida',
  'GA': 'Georgia',
  'HI': 'Hawaii',
  'ID': 'Idaho',
  'IL': 'Illinois',
  'IN': 'Indiana',
  'IA': 'Iowa',
  'KS': 'Kansas',
  'KY': 'Kentucky',
  'LA': 'Louisiana',
  'ME': 'Maine',
  'MD': 'Maryland',
  'MA': 'Massachusetts',
  'MI': 'Michigan',
  'MN': 'Minnesota',
  'MS': 'Mississippi',
  'MO': 'Missouri',
  'MT': 'Montana',
  'NE': 'Nebraska',
  'NV': 'Nevada',
  'NH': 'New Hampshire',
  'NJ': 'New Jersey',
  'NM': 'New Mexico',
  'NY': 'New York',
  'NC': 'North Carolina',
  'ND': 'North Dakota',
  'OH': 'Ohio',
  'OK': 'Oklahoma',
  'OR': 'Oregon',
  'PA': 'Pennsylvania',
  'RI': 'Rhode Island',
  'SC': 'South Carolina',
  'SD': 'South Dakota',
  'TN': 'Tennessee',
  'TX': 'Texas',
  'UT': 'Utah',
  'VT': 'Vermont',
  'VA': 'Virginia',
  'WA': 'Washington',
  'WV': 'West Virginia',
  'WI': 'Wisconsin',
  'WY': 'Wyoming',
};

const sourceUrl =
    'https://www.senate.gov/general/contact_information/senators_cfm.xml';

void main(List<String> args) async {
  var parser = ArgParser();
  parser.addOption('file');
  parser.addOption('url', defaultsTo: sourceUrl);

  String contents;

  final network = true;

  if (network) {
    contents = await http.read(Uri.parse(sourceUrl));
  } else {
    final file = File('senators_cfm.xml');
    contents = file.readAsStringSync();
  }

  final document = XmlDocument.parse(contents);

  var states = <String, List<Senator>>{};

  for (var member in document.findAllElements('member')) {
    var firstName = member.findElements('first_name').first.innerText.trim();
    var lastName = member.findElements('last_name').first.innerText.trim();
    var stateCode = member.findAllElements('state').first.innerText.trim();
    var state = statesList[stateCode] ?? 'ERROR';
    if (state == 'ERROR') {
      throw StateError('Unknown state code in senators XML: $stateCode');
    }

    var members = states[state];

    if (members == null) {
      members = [];
      states[state] = members;
    }

    members.add(Senator(firstName: firstName, lastName: lastName));
  }

  if (states.containsKey('ERROR')) {
    throw StateError('Encountered ERROR state key in senators output.');
  }

  var json = jsonEncode(states);
  final outFile = File(
    Platform.script.resolve('../lib/data/senators.json').toFilePath(),
  );
  outFile.writeAsStringSync(json, flush: true);
  stdout.writeln(
    'Wrote senators for ${states.length} states to ${outFile.path}',
  );
}
