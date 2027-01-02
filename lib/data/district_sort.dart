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

final _leadingDigits = RegExp(r'^\d+');

/// Compares congressional district labels in natural numeric order
/// (`1st`, `2nd`, ..., `10th`, ..., `20th`) rather than lexicographically,
/// placing numbered districts before non-numeric labels (such as `At Large`).
int compareDistricts(String a, String b) {
  final aMatch = _leadingDigits.firstMatch(a);
  final bMatch = _leadingDigits.firstMatch(b);
  if (aMatch != null && bMatch != null) {
    final cmp = int.parse(
      aMatch.group(0)!,
    ).compareTo(int.parse(bMatch.group(0)!));
    return cmp != 0 ? cmp : a.compareTo(b);
  }
  if (aMatch != null) return -1;
  if (bMatch != null) return 1;
  return a.compareTo(b);
}
