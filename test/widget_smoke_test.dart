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

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/screens/learnscreen.dart';
import 'package:uscis_test/screens/mainscreen.dart';
import 'package:uscis_test/screens/viewscreen.dart';
import 'package:uscis_test/services/link_launcher.dart';
import 'package:uscis_test/services/voice_service.dart';
import 'package:uscis_test/state/prefs.dart';

import 'helpers/fake_voice_service.dart';

Future<(PrefsStorage, QuestionStorage, FakeVoiceService, List<Uri>)>
_createAppDeps({Map<String, Object> initialPrefs = const {}}) async {
  SharedPreferences.setMockInitialValues(initialPrefs);
  final prefs = PrefsStorage();
  await prefs.initState();
  final storage = QuestionStorage(prefs)..initState();
  final voice = FakeVoiceService();
  final launched = <Uri>[];
  return (prefs, storage, voice, launched);
}

Widget _wrapApp({
  required PrefsStorage prefs,
  required QuestionStorage storage,
  required FakeVoiceService voice,
  required List<Uri> launched,
  required Widget home,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: prefs),
    ChangeNotifierProvider.value(value: storage),
    Provider<VoiceService>.value(value: voice),
    Provider<LinkLauncher>.value(
      value: LinkLauncher(
        launcher: (uri) async {
          launched.add(uri);
          return true;
        },
      ),
    ),
  ],
  child: MaterialApp(
    home: home,
    routes: {
      LearnScreen.routeName: (_) => const LearnScreen(),
      ViewScreen.routeName: (_) => const ViewScreen(),
    },
  ),
);

void main() {
  test('buildReportQuestionUri encodes spaces as %20 with metadata', () {
    final uri = buildReportQuestionUri(
      questionNumber: '42',
      dataDate: '2027-01-01',
      appVersion: '1.1.1',
    );

    expect(uri.scheme, 'mailto');
    expect(uri.path, reportEmailAddress);
    expect(uri.toString(), isNot(contains('+')));
    expect(uri.toString(), contains('%20'));

    final decoded = Uri.decodeComponent(uri.query);
    expect(decoded, contains('Question #42'));
    expect(decoded, contains('Question #: 42'));
    expect(decoded, contains('App version: 1.1.1'));
    expect(decoded, contains('Officials data date: 2027-01-01'));
  });

  testWidgets('MainScreen displays freshness banner and drawer updates prefs', (
    tester,
  ) async {
    final (prefs, storage, voice, launched) = await _createAppDeps();
    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        storage: storage,
        voice: voice,
        launched: launched,
        home: const MainScreen(),
      ),
    );

    expect(find.text('Review the 2025 exam questions.'), findsOneWidget);
    expect(
      find.textContaining('Officials data as of ${storage.dataDate}'),
      findsOneWidget,
    );
    expect(
      find.textContaining('uscis.gov/citizenship/testupdates'),
      findsOneWidget,
    );
    expect(find.text('Location Not Selected'), findsOneWidget);

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButton<TestVersion>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2008 (100 questions)').last);
    await tester.pumpAndSettle();
    expect(prefs.testVersion, TestVersion.v2008);

    await tester.tap(find.text('Show only 65+ Questions'));
    await tester.pumpAndSettle();
    expect(prefs.over65Only, isTrue);

    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('California').last);
    await tester.pumpAndSettle();

    expect(prefs.region, 'California');
    expect(prefs.district, storage.districts.first);

    await tester.tapAt(const Offset(750, 300));
    await tester.pumpAndSettle();
    expect(find.text('Review the 2008 exam questions.'), findsOneWidget);
  });

  testWidgets('ViewScreen stars, expands, and builds mailto report link', (
    tester,
  ) async {
    final (prefs, storage, voice, launched) = await _createAppDeps();
    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        storage: storage,
        voice: voice,
        launched: launched,
        home: const ViewScreen(),
      ),
    );

    final firstStar = find.byTooltip('Star question').first;
    await tester.tap(firstStar);
    await tester.pumpAndSettle();
    expect(find.text('Starred'), findsOneWidget);

    final firstQuestionNumber = storage.questions.keys.first;
    final firstQuestionText = storage.questions[firstQuestionNumber]!.question;
    await tester.tap(find.text(firstQuestionText).first);
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.text('Report a problem with this question').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report a problem with this question').first);
    await tester.pumpAndSettle();

    expect(launched, hasLength(1));
    final uri = launched.single;
    expect(uri.scheme, 'mailto');
    expect(uri.toString(), isNot(contains('+')));
    final decoded = Uri.decodeComponent(uri.query);
    expect(decoded, contains('Question #: $firstQuestionNumber'));
    expect(decoded, contains('App version: $appVersionDisplay'));
    expect(decoded, contains('Officials data date: ${storage.dataDate}'));
  });

  testWidgets('LearnScreen shows answer, reports issue, and opens progress', (
    tester,
  ) async {
    final (prefs, storage, voice, launched) = await _createAppDeps();
    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        storage: storage,
        voice: voice,
        launched: launched,
        home: const LearnScreen(),
      ),
    );

    await tester.tap(find.text('Show Answer'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Report a problem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report a problem'));
    await tester.pumpAndSettle();
    expect(launched, hasLength(1));
    expect(launched.single.scheme, 'mailto');
    expect(launched.single.toString(), isNot(contains('+')));
    expect(
      Uri.decodeComponent(launched.single.query),
      contains('Officials data date: ${storage.dataDate}'),
    );

    await tester.tap(find.byTooltip('View practice progress'));
    await tester.pumpAndSettle();
    expect(find.text('Practice Progress'), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('Practice Progress'), findsNothing);
  });

  testWidgets('MainScreen shows one-time upgrade and redistricting prompts', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    try {
      final (prefs, storage, voice, launched) = await _createAppDeps(
        initialPrefs: {
          PrefsStorage.masteredKey: ['1'],
          PrefsStorage.regionKey: 'California',
          PrefsStorage.districtKey: '1st',
        },
      );
      await tester.pumpWidget(
        _wrapApp(
          prefs: prefs,
          storage: storage,
          voice: voice,
          launched: launched,
          home: const MainScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Which test are you taking?'), findsOneWidget);
      expect(find.text('Please re-confirm your district'), findsOneWidget);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.tap(find.text('Find on house.gov'));
      await tester.pumpAndSettle();
      expect(launched, [findRepresentativeUri]);

      await tester.tap(find.text('Looks right'));
      await tester.pumpAndSettle();
      expect(find.text('Please re-confirm your district'), findsNothing);
      expect(prefs.needsDistrictConfirmation, isFalse);

      await tester.tap(find.text('Use 2025 Test'));
      await tester.pumpAndSettle();
      expect(find.text('Which test are you taking?'), findsNothing);
      expect(prefs.needsTestVersionPrompt, isFalse);
      expect(prefs.testVersion, TestVersion.v2025);
      expect(find.text('Review the 2025 exam questions.'), findsOneWidget);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('LearnScreen typed-answer fallback grades wrong and right', (
    tester,
  ) async {
    final (prefs, storage, voice, launched) = await _createAppDeps();
    final allOther = storage.questions.keys.where((k) => k != '2').toSet();
    prefs.saveStudyState(
      randomizedQuestions: const [],
      workingSet: const {'2'},
      rightOnce: const {},
      rightTwice: const {},
      mastered: allOther,
      notify: false,
    );

    await tester.pumpWidget(
      _wrapApp(
        prefs: prefs,
        storage: storage,
        voice: voice,
        launched: launched,
        home: const LearnScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Empty input is ignored.
    await tester.tap(find.byKey(const ValueKey('typed-answer-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Show Answer'), findsOneWidget);

    // Wrong typed answer reveals answers labeled "You answered:".
    await tester.enterText(
      find.byKey(const ValueKey('typed-answer-field')),
      'wrong guess',
    );
    await tester.tap(find.byKey(const ValueKey('typed-answer-submit')));
    await tester.pumpAndSettle();
    expect(find.text('You answered: wrong guess'), findsOneWidget);
    expect(find.text('Next Question'), findsOneWidget);

    // Advance and submit the right typed answer to advance streak.
    await tester.tap(find.text('Next Question'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('typed-answer-field')),
      'Constitution',
    );
    await tester.tap(find.byKey(const ValueKey('typed-answer-submit')));
    await tester.pumpAndSettle();
    expect(prefs.rightOnce, {'2'});
  });

  group('Accessibility guidelines', () {
    for (final entry in <(String, Widget)>[
      ('MainScreen', const MainScreen()),
      ('ViewScreen', const ViewScreen()),
      ('LearnScreen', const LearnScreen()),
    ]) {
      testWidgets('${entry.$1} meets tap-target, label, and contrast checks', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        try {
          final (prefs, storage, voice, launched) = await _createAppDeps();
          await tester.pumpWidget(
            _wrapApp(
              prefs: prefs,
              storage: storage,
              voice: voice,
              launched: launched,
              home: entry.$2,
            ),
          );
          await tester.pumpAndSettle();

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          handle.dispose();
        }
      });
    }
  });
}
