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

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;
import 'package:json_annotation/json_annotation.dart';
import 'package:uscis_test/data/district_sort.dart';
import 'package:xml/xml.dart';

import 'data_meta.dart';

part 'generate_members.g.dart';

@JsonSerializable()
class Member {
  @JsonKey(name: 'first_name')
  String firstName;

  @JsonKey(name: 'last_name')
  String lastName;

  String district;

  Member({
    required this.firstName,
    required this.lastName,
    required this.district,
  });

  factory Member.fromJson(Map<String, dynamic> json) => _$MemberFromJson(json);

  Map<String, dynamic> toJson() => _$MemberToJson(this);
}

const sourceUrl = 'https://clerk.house.gov/xml/lists/MemberData.xml';

void main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('file')
    ..addOption('url', defaultsTo: sourceUrl);
  final parsed = parser.parse(args);
  final filePath = parsed.option('file');
  final url = parsed.option('url')!;

  final String contents;
  if (filePath != null) {
    contents = File(filePath).readAsStringSync();
  } else {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode != 200) {
      throw HttpException(
        'Failed to fetch representatives: HTTP ${response.statusCode}',
        uri: Uri.parse(url),
      );
    }
    contents = utf8.decode(response.bodyBytes);
  }

  final document = XmlDocument.parse(contents);

  final states = SplayTreeMap<String, List<Member>>();

  for (var member in document.findAllElements('member')) {
    var memberInfoNode = member.findElements('member-info').first;
    var firstName = memberInfoNode
        .findElements('firstname')
        .first
        .innerText
        .trim();
    var lastName = memberInfoNode
        .findElements('lastname')
        .first
        .innerText
        .trim();
    var state = memberInfoNode
        .findAllElements('state-fullname')
        .first
        .innerText
        .trim();
    if (state == 'Virgin Islands') {
      state = 'US Virgin Islands';
    }
    var district = memberInfoNode
        .findElements('district')
        .first
        .innerText
        .trim();

    var members = states[state];

    if (members == null) {
      members = [];
      states[state] = members;
    }

    members.add(
      Member(firstName: firstName, lastName: lastName, district: district),
    );
  }

  if (states.length != 56) {
    throw StateError(
      'Expected 56 states/territories, parsed ${states.length}.',
    );
  }
  for (final members in states.values) {
    members.sort((a, b) => compareDistricts(a.district, b.district));
  }

  final encoded = const JsonEncoder.withIndent('  ').convert(states);
  final outFile = File(
    Platform.script.resolve('../lib/data/representatives.json').toFilePath(),
  );
  outFile.writeAsStringSync('$encoded\n', flush: true);
  stdout.writeln(
    'Wrote representatives for ${states.length} states/territories to ${outFile.path}',
  );
  writeDataMeta();
}
