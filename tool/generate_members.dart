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
  var parser = ArgParser();
  parser.addOption('file');
  parser.addOption('url', defaultsTo: sourceUrl);

  String contents;

  final network = true;

  if (network) {
    final response = await http.get(Uri.parse(sourceUrl));
    if (response.statusCode != 200) {
      throw HttpException(
        'Failed to fetch representatives: HTTP ${response.statusCode}',
        uri: Uri.parse(sourceUrl),
      );
    }
    contents = utf8.decode(response.bodyBytes);
  } else {
    final file = File('MemberData.xml');
    contents = file.readAsStringSync();
  }

  final document = XmlDocument.parse(contents);

  var states = <String, List<Member>>{};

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

  var json = jsonEncode(states);
  final outFile = File(
    Platform.script.resolve('../lib/data/representatives.json').toFilePath(),
  );
  outFile.writeAsStringSync(json, flush: true);
  stdout.writeln(
    'Wrote representatives for ${states.length} states/territories to ${outFile.path}',
  );
}
