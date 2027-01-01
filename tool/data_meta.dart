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

import 'dart:convert';
import 'dart:io';

void writeDataMeta({DateTime? now}) {
  final date = (now ?? DateTime.now()).toUtc().toIso8601String().substring(
    0,
    10,
  );
  final outPath = Platform.script
      .resolve('../lib/data/data_meta.json')
      .toFilePath();
  final encoded = const JsonEncoder.withIndent(
    '  ',
  ).convert({'dataDate': date});
  File(outPath).writeAsStringSync('$encoded\n', flush: true);
  stdout.writeln('Updated dataDate=$date in $outPath');
}
