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
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:uscis_test/state/prefs.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/questionchecker.dart';

class LearnLogic extends ChangeNotifier {
  static const int targetWorkingSetSize = 10;

  final PrefsStorage _prefs;
  final Random _random;

  final Map<String, Question> _questions;
  List<String> _randomizedQuestions;
  Set<String> _workingSet;
  Set<String> _rightOnce;
  Set<String> _rightTwice;
  Set<String> _mastered;

  UnmodifiableSetView<String> get workingSet =>
      UnmodifiableSetView<String>(_workingSet);
  UnmodifiableSetView<String> get rightOnce =>
      UnmodifiableSetView<String>(_rightOnce);
  UnmodifiableSetView<String> get rightTwice =>
      UnmodifiableSetView<String>(_rightTwice);
  UnmodifiableSetView<String> get mastered =>
      UnmodifiableSetView<String>(_mastered);

  LearnLogic._(
    this._questions,
    this._randomizedQuestions,
    this._workingSet,
    this._rightOnce,
    this._rightTwice,
    this._mastered,
    this._prefs,
    this._random,
  ) {
    _selectNextQuestion();
  }

  /// Initialize local question array
  /// Get from prefs, init and persist if it doesn't exist
  factory LearnLogic(final BuildContext context) => LearnLogic.withDeps(
    context.read<PrefsStorage>(),
    context.read<QuestionStorage>(),
  );

  factory LearnLogic.withDeps(
    final PrefsStorage prefs,
    final QuestionStorage storage, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final questions = Map<String, Question>.from(storage.questions);
    final validKeys = questions.keys.toSet();

    final mastered = (prefs.mastered).where(validKeys.contains).toSet();
    final rightOnce = (prefs.rightOnce)
        .where((id) => validKeys.contains(id) && !mastered.contains(id))
        .toSet();
    final rightTwice = (prefs.rightTwice)
        .where((id) => validKeys.contains(id) && !mastered.contains(id))
        .toSet();

    final workingSet = (prefs.workingSet ?? <String>{})
        .where((id) => validKeys.contains(id) && !mastered.contains(id))
        .toSet();

    final randomizedQuestions = (prefs.randomizedQuestions ?? <String>[])
        .where(
          (id) =>
              validKeys.contains(id) &&
              !mastered.contains(id) &&
              !workingSet.contains(id),
        )
        .toSet()
        .toList();

    // Add any unmastered questions missing from both workingSet and
    // randomizedQuestions (e.g., after toggling over65Only off or fresh start).
    final tracked = <String>{
      ...mastered,
      ...workingSet,
      ...randomizedQuestions,
    };
    final missing = validKeys.where((id) => !tracked.contains(id)).toList()
      ..shuffle(rng);
    randomizedQuestions.addAll(missing);

    _fillWorkingSet(workingSet, randomizedQuestions);

    debugPrint('Questions: ${randomizedQuestions.toString()}');
    debugPrint('Working Set: ${workingSet.toString()}');
    debugPrint('Right Once: ${rightOnce.toString()}');
    debugPrint('Right Twice: ${rightTwice.toString()}');
    debugPrint('Mastered: ${mastered.toString()}');

    prefs.saveStudyState(
      randomizedQuestions: randomizedQuestions,
      workingSet: workingSet,
      rightOnce: rightOnce,
      rightTwice: rightTwice,
      mastered: mastered,
      notify: false,
    );

    return LearnLogic._(
      questions,
      randomizedQuestions,
      workingSet,
      rightOnce,
      rightTwice,
      mastered,
      prefs,
      rng,
    );
  }

  double get progress =>
      _questions.isEmpty ? 0.0 : _mastered.length / _questions.length;

  bool get isComplete => _currentQuestion == null || _workingSet.isEmpty;

  Question? get currentQuestion =>
      _currentQuestion != null ? _questions[_currentQuestion] : null;

  Question get question => _questions[_currentQuestion]!;

  QuestionChecker? _questionChecker;

  String? _currentQuestion;

  void _selectNextQuestion() {
    if (_workingSet.isEmpty) {
      _currentQuestion = null;
      _questionChecker = null;
      return;
    }

    final candidates = _workingSet.toList();
    final next = candidates[_random.nextInt(candidates.length)];
    final nextQuestion = _questions[next];
    if (nextQuestion == null) {
      _currentQuestion = null;
      _questionChecker = null;
      return;
    }

    _currentQuestion = nextQuestion.number;
    _questionChecker = QuestionChecker(nextQuestion);
  }

  void nextQuestion() {
    _selectNextQuestion();
    notifyListeners();
  }

  static void _fillWorkingSet(
    Set<String> workingSet,
    List<String> randomizedQuestions,
  ) {
    while (workingSet.length < targetWorkingSetSize &&
        randomizedQuestions.isNotEmpty) {
      workingSet.add(randomizedQuestions.removeLast());
    }
  }

  void resetProgress() {
    _mastered.clear();
    _rightOnce.clear();
    _rightTwice.clear();
    _workingSet.clear();
    _randomizedQuestions = _questions.keys.toList()..shuffle(_random);

    _fillWorkingSet(_workingSet, _randomizedQuestions);

    _prefs.mastered = _mastered;
    _prefs.rightOnce = _rightOnce;
    _prefs.rightTwice = _rightTwice;
    _prefs.workingSet = _workingSet;
    _prefs.randomizedQuestions = _randomizedQuestions;

    _selectNextQuestion();
    notifyListeners();
  }

  // Used for any time that a right answer shouldn't count as "Right",
  // such as if "show answer" is displayed, or a duplicate answer, etc.
  void cancelQuestion() {
    final checker = _questionChecker;
    if (checker == null) return;
    checker.cancelled = true;
    if (_rightOnce.remove(_currentQuestion)) {
      _prefs.rightOnce = _rightOnce;
    }
    if (_rightTwice.remove(_currentQuestion)) {
      _prefs.rightTwice = _rightTwice;
    }
  }

  QuestionStatus checkAnswer(final String origAnswer) {
    final checker = _questionChecker;
    final currentQuestion = _currentQuestion;
    if (checker == null || currentQuestion == null) {
      throw Exception('Current Question is somehow null!');
    }

    return _applyCheckResult(checker.checkAnswer(origAnswer), currentQuestion);
  }

  QuestionStatus checkTranscript(
    final String primary, {
    List<String> alternates = const [],
  }) {
    final checker = _questionChecker;
    final currentQuestion = _currentQuestion;
    if (checker == null || currentQuestion == null) {
      throw Exception('Current Question is somehow null!');
    }

    return _applyCheckResult(
      checker.checkTranscript(primary, alternates: alternates),
      currentQuestion,
    );
  }

  QuestionStatus _applyCheckResult(
    QuestionStatus status,
    String currentQuestion,
  ) {
    debugPrint(status.toString());

    switch (status) {
      case QuestionStatus.correctOnce:
        if (_rightTwice.contains(currentQuestion)) {
          _rightTwice.remove(currentQuestion);
          _mastered.add(currentQuestion);
          _workingSet.remove(currentQuestion);

          if (_randomizedQuestions.isNotEmpty) {
            var newQuestion = _randomizedQuestions.removeLast();
            debugPrint('Adding: $newQuestion');
            _workingSet.add(newQuestion);
          }
          _prefs.randomizedQuestions = _randomizedQuestions;
          _prefs.rightTwice = _rightTwice;
          _prefs.mastered = _mastered;
          _prefs.workingSet = _workingSet;

          return QuestionStatus.correctThrice;
        }

        if (_rightOnce.contains(currentQuestion)) {
          _rightOnce.remove(currentQuestion);
          _rightTwice.add(currentQuestion);
          _prefs.rightOnce = _rightOnce;
          _prefs.rightTwice = _rightTwice;
          return QuestionStatus.correctTwice;
        }

        _rightOnce.add(currentQuestion);
        _prefs.rightOnce = _rightOnce;
        return QuestionStatus.correctOnce;
      case QuestionStatus.incorrect:
        cancelQuestion();
        return status;
      default:
        return status;
    }
  }
}
