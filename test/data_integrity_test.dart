import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uscis_test/state/prefs.dart';
import 'package:uscis_test/data/question.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Data integrity', () {
    late PrefsStorage prefs;
    late QuestionStorage storage;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = PrefsStorage();
      await prefs.initState();
      storage = QuestionStorage(prefs);
      storage.initState();
    });

    test('loads 100 questions with 20 over-65 questions', () {
      expect(storage.questions.length, 100);

      prefs.over65Only = true;
      expect(storage.questions.length, 20);
    });

    test('has expected capitals including spelling fixes', () {
      prefs.region = 'Montana';
      expect(storage.questions['44']?.answers, ['Helena']);

      prefs.region = 'North Dakota';
      expect(storage.questions['44']?.answers, ['Bismarck']);
    });

    test('has updated national officials', () {
      final questions = storage.questions;
      expect(questions['28']?.answers, contains('Donald J. Trump'));
      expect(questions['29']?.answers, contains('JD Vance'));
      expect(questions['39']?.answers, contains('nine (9)'));
      expect(questions['40']?.answers, contains('John Roberts'));
      expect(questions['46']?.answers, contains('Republican (Party)'));
      expect(questions['47']?.answers, contains('Mike Johnson'));
    });

    test('all 50 states have non-empty governors, capitals, and senators', () {
      final territories = {
        'American Samoa',
        'Guam',
        'Northern Mariana Islands',
        'Puerto Rico',
        'US Virgin Islands',
      };
      final states = storage.states
          .where((s) => !territories.contains(s))
          .toList();
      expect(states.length, 50);

      for (final state in states) {
        prefs.region = state;
        final questions = storage.questions;
        final capital = questions['44']?.answers ?? [];
        final governor = questions['43']?.answers ?? [];
        final senators = questions['20']?.answers ?? [];

        expect(
          capital.isNotEmpty && capital.first.isNotEmpty,
          isTrue,
          reason: 'Missing capital for $state',
        );
        expect(
          governor.isNotEmpty && governor.first.isNotEmpty,
          isTrue,
          reason: 'Missing governor for $state',
        );
        expect(
          senators.isNotEmpty && senators.first.isNotEmpty,
          isTrue,
          reason: 'Missing senators for $state',
        );
      }
    });

    test('starredQuestions filters safely when over65Only is toggled', () {
      // Question 1 is not over65; question 6 is over65.
      expect(storage.questions['1']?.over65, isFalse);
      expect(storage.questions['6']?.over65, isTrue);

      storage.toggleStar('1');
      storage.toggleStar('6');
      expect(storage.starredQuestions.map((q) => q.number), ['1', '6']);

      prefs.over65Only = true;
      expect(storage.starredQuestions.map((q) => q.number), ['6']);
    });
  });
}
