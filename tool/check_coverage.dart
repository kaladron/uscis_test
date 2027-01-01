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

class _FileCoverage {
  int linesFound = 0;
  int linesHit = 0;
  int branchesFound = 0;
  int branchesHit = 0;

  void add(_FileCoverage other) {
    linesFound += other.linesFound;
    linesHit += other.linesHit;
    branchesFound += other.branchesFound;
    branchesHit += other.branchesHit;
  }

  double get linePercent =>
      linesFound == 0 ? 100.0 : 100.0 * linesHit / linesFound;

  double get branchPercent =>
      branchesFound == 0 ? 100.0 : 100.0 * branchesHit / branchesFound;
}

Map<String, _FileCoverage> _parseLcov(String content) {
  final byFile = <String, _FileCoverage>{};
  String? currentFile;

  for (final rawLine in content.split('\n')) {
    final line = rawLine.trim();
    if (line.startsWith('SF:')) {
      currentFile = line.substring(3).replaceAll('\\', '/');
      byFile.putIfAbsent(currentFile, _FileCoverage.new);
    } else if (currentFile != null && line.startsWith('DA:')) {
      final cov = byFile[currentFile]!;
      cov.linesFound++;
      if (int.parse(line.substring(3).split(',')[1]) > 0) cov.linesHit++;
    } else if (currentFile != null && line.startsWith('BRDA:')) {
      final cov = byFile[currentFile]!;
      cov.branchesFound++;
      final taken = line.substring(5).split(',')[3];
      if (taken != '-' && int.parse(taken) > 0) cov.branchesHit++;
    }
  }
  return byFile;
}

_FileCoverage _sumGroup(Map<String, _FileCoverage> byFile, String? prefix) {
  final total = _FileCoverage();
  byFile.forEach((file, cov) {
    if (prefix == null || file.startsWith(prefix)) total.add(cov);
  });
  return total;
}

bool _checkFloor(String label, _FileCoverage cov, double minPercent) {
  final pct = cov.branchPercent;
  final status = pct + 1e-9 >= minPercent ? 'PASS' : 'FAIL';
  stdout.writeln(
    '[$status] $label: branches ${cov.branchesHit}/${cov.branchesFound} '
    '(${pct.toStringAsFixed(1)}%, floor ${minPercent.toStringAsFixed(1)}%)',
  );
  return status == 'PASS';
}

void main(List<String> args) {
  final parser = ArgParser()
    ..addOption('lcov', defaultsTo: 'coverage/lcov.info')
    ..addOption('min-overall', defaultsTo: '70.0')
    ..addOption('min-matching', defaultsTo: '100.0')
    ..addOption('min-data', defaultsTo: '90.0');
  final parsed = parser.parse(args);

  final lcovFile = File(parsed.option('lcov')!);
  if (!lcovFile.existsSync()) {
    stderr.writeln('Coverage file not found: ${lcovFile.path}');
    exit(1);
  }

  final byFile = _parseLcov(lcovFile.readAsStringSync());
  if (byFile.isEmpty) {
    stderr.writeln('Coverage file is empty: ${lcovFile.path}');
    exit(1);
  }

  final files = byFile.keys.toList()..sort();
  for (final file in files) {
    final cov = byFile[file]!;
    stdout.writeln(
      '$file: lines ${cov.linesHit}/${cov.linesFound} '
      '(${cov.linePercent.toStringAsFixed(1)}%), '
      'branches ${cov.branchesHit}/${cov.branchesFound} '
      '(${cov.branchPercent.toStringAsFixed(1)}%)',
    );
  }

  stdout.writeln('');
  final okOverall = _checkFloor(
    'Overall',
    _sumGroup(byFile, null),
    double.parse(parsed.option('min-overall')!),
  );
  final okMatching = _checkFloor(
    'lib/matching/',
    _sumGroup(byFile, 'lib/matching/'),
    double.parse(parsed.option('min-matching')!),
  );
  final okData = _checkFloor(
    'lib/data/',
    _sumGroup(byFile, 'lib/data/'),
    double.parse(parsed.option('min-data')!),
  );

  if (!okOverall || !okMatching || !okData) {
    stderr.writeln('One or more branch coverage floors failed.');
    exit(1);
  }
}
