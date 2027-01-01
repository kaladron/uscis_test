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

import 'package:test/test.dart';

import '../tool/check_complexity.dart';

void main() {
  group('measureComplexity', () {
    test('simple function, method, and constructor have complexity 1', () {
      const source = '''
int add(int a, int b) => a + b;

class Greeter {
  Greeter();
  String greet(String name) => 'Hello, \$name';
}
''';
      final results = measureComplexity(source);
      expect(results.map((r) => '${r.name}:${r.complexity}').toList(), [
        'add:1',
        'Greeter:1',
        'Greeter.greet:1',
      ]);
    });

    test('counts statements, loops, collection elements, and catch', () {
      const source = '''
List<int> process(List<int> items, bool flag) {
  final out = <int>[
    if (flag) 0,
    for (final item in items) item,
  ];
  if (flag) {
    for (var i = 0; i < out.length; i++) {
      while (false) {}
      do {} while (false);
    }
  }
  try {
    return out;
  } catch (_) {
    return [];
  }
}
''';
      final results = measureComplexity(source);
      // base 1 + if elem + for elem + if stmt + for stmt + while + do + catch = 8
      expect(results.single.complexity, 8);
    });

    test('counts switch cases, logical operators, null coalescing, ternary', () {
      const source = '''
int decide(int x, int? y, bool a, bool b) {
  y ??= x;
  final z = (a && b || x > 0) ? (y ?? 0) : 1;
  switch (z) {
    case 0:
      return 1;
    case 1:
      return 2;
    default:
      return switch (x) {
        0 => 0,
        1 => 1,
        _ => 2,
      };
  }
}
''';
      final results = measureComplexity(source);
      // base 1 + ??= + && + || + ?: + ?? + case 0 + case 1 + switch expr (0, 1) = 10
      expect(results.single.complexity, 10);
    });

    test(
      'counts closure branches in enclosing method, not nested functions',
      () {
        const source = '''
int outer(List<int> values) {
  int helper(int v) {
    if (v > 0) return v;
    return -v;
  }
  return values.where((v) => v > 0 && v < 10).map(helper).length;
}
''';
        final results = measureComplexity(source);
        final byName = {for (final r in results) r.name: r.complexity};
        expect(byName['outer'], 2); // base 1 + && inside inline closure
        expect(byName['helper'], 2); // base 1 + if inside nested function
      },
    );

    test('reports function exceeding max threshold of 10', () {
      const source = '''
int complex(int x) {
  if (x == 1) return 1;
  if (x == 2) return 2;
  if (x == 3) return 3;
  if (x == 4) return 4;
  if (x == 5) return 5;
  if (x == 6) return 6;
  if (x == 7) return 7;
  if (x == 8) return 8;
  if (x == 9) return 9;
  if (x == 10) return 10;
  return 0;
}
''';
      final results = measureComplexity(source);
      expect(results.single.complexity, 11);
      expect(results.single.complexity > 10, isTrue);
    });
  });
}
