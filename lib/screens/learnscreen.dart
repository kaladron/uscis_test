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

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uscis_test/state/learnlogic.dart';
import 'package:uscis_test/matching/questionchecker.dart';

class LearnScreen extends StatelessWidget {
  static const routeName = '/question';

  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (context) => LearnLogic(context),
        lazy: false,
      ),
    ],
    child: _LearnScreenImpl(),
  );
}

class _LearnScreenImpl extends StatefulWidget {
  @override
  _LearnScreenImplState createState() => _LearnScreenImplState();
}

const Widget _wrongMark = Text(
  '✗',
  style: TextStyle(fontSize: 112, color: Colors.red),
);

const _rightOnceMark = Text(
  '✓',
  style: TextStyle(fontSize: 112, color: Colors.green),
);

const _cancelledRightMark = Text(
  '✓',
  style: TextStyle(fontSize: 112, color: Colors.blueGrey),
);

const _rightTwiceMark = Text(
  '✓ ✓',
  style: TextStyle(fontSize: 112, color: Colors.green),
);

const _rightThriceMark = Text(
  '✓ ✓ ✓',
  style: TextStyle(fontSize: 112, color: Colors.green),
);

class _LearnScreenImplState extends State<_LearnScreenImpl> {
  final speech = SpeechToText();
  final flutterTts = FlutterTts();

  var _showAnswerMark = false;
  var _answerMark = _wrongMark;

  Color _micButtonBackground = Colors.red;
  Color _micButtonForeground = Colors.white;

  var _resultText = '';

  var _answerVisible = false;

  @override
  void dispose() {
    speech.stop();
    flutterTts.stop();
    super.dispose();
  }

  void _resetMicButton() {
    _micButtonBackground = Colors.red;
    _micButtonForeground = Colors.white;
  }

  @override
  Widget build(final BuildContext context) {
    final learnLogic = context.watch<LearnLogic>();

    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      body: learnLogic.isComplete
          ? _buildCompleteView(context, learnLogic)
          : Stack(
              children: [
                rightWrong(),
                Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        learnLogic.currentQuestion!.question,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    Column(
                      children: [
                        MaterialButton(
                          onPressed: startListening,
                          shape: const CircleBorder(),
                          padding: const EdgeInsets.all(16),
                          color: _micButtonBackground,
                          child: Icon(
                            Icons.mic_none_outlined,
                            size: 24,
                            color: _micButtonForeground,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('Tap mic to answer'),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: Divider(
                        height: 2,
                        thickness: 1,
                        indent: 5,
                        endIndent: 5,
                      ),
                    ),
                    if (!_answerVisible)
                      ElevatedButton(
                        onPressed: _showAnswer,
                        child: const Text('Show Answer'),
                      ),
                    if (_answerVisible) ...[
                      ElevatedButton(
                        onPressed: _nextQuestion,
                        child: const Text('Next Question'),
                      ),
                      incorrectAnswer(),
                    ],
                    const Spacer(),
                    const ProgressCard(),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildCompleteView(BuildContext context, LearnLogic learnLogic) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.celebration, size: 72, color: Colors.green),
              const SizedBox(height: 16),
              Text(
                'All questions mastered!',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              const Text(
                'You answered every question correctly three times.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  _resetQuestionState();
                  learnLogic.resetProgress();
                },
                child: const Text('Practice Again'),
              ),
            ],
          ),
        ),
      );

  Widget incorrectAnswer() {
    final question = context.watch<LearnLogic>().currentQuestion;
    if (question == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.all(12),
      child: SingleChildScrollView(
        child: Row(
          children: [
            Flexible(
              fit: FlexFit.tight,
              child: Row(
                children: [
                  Flexible(
                    fit: FlexFit.tight,
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_resultText != '') Text('I heard: $_resultText'),
                        for (var i in question.answers) Text('• $i'),
                      ],
                    ),
                  ),
                  Flexible(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ElevatedButton(
                        onPressed: _speakAnswers,
                        child: const Icon(
                          Icons.play_circle_filled_rounded,
                          size: 32,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget rightWrong() => AnimatedOpacity(
    opacity: _showAnswerMark ? 1.0 : 0.0,
    onEnd: _fadeOut,
    duration: const Duration(milliseconds: 500),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [Center(child: _answerMark)],
    ),
  );

  void _speakAnswers() async {
    await flutterTts.setLanguage('en-US');

    if (!mounted) return;
    final question = context.read<LearnLogic>().currentQuestion;
    if (question == null) return;
    var spokenAnswers = question.answers.join('.  ');
    await flutterTts.speak(spokenAnswers);
  }

  void _resetQuestionState() {
    _answerVisible = false;
    _resultText = '';
    _resetMicButton();
  }

  void _nextQuestion() {
    _resetQuestionState();
    context.read<LearnLogic>().nextQuestion();
  }

  void _showAnswer() {
    context.read<LearnLogic>().cancelQuestion();
    setState(() {
      _answerVisible = true;
    });
  }

  Future<void> startListening() async {
    final available = await speech.initialize(
      debugLogging: false,
      onError: _onSpeechError,
      onStatus: _onSpeechStatus,
    );

    if (!mounted) return;
    if (!available) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Speech recognition is unavailable. Check microphone permission.',
          ),
        ),
      );
      setState(_resetMicButton);
      return;
    }

    setState(() {
      _micButtonBackground = Colors.white;
      _micButtonForeground = Colors.red;
    });

    await speech.listen(
      onResult: resultListener,
      listenOptions: SpeechListenOptions(
        listenFor: const Duration(seconds: 5),
        pauseFor: const Duration(seconds: 5),
        partialResults: false,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );
  }

  void _onSpeechStatus(String status) {
    debugPrint('speech status: $status');
    if (status == 'notListening' || status == 'done') {
      if (!mounted) return;
      setState(_resetMicButton);
    }
  }

  void _onSpeechError(SpeechRecognitionError error) {
    debugPrint(error.errorMsg);
    if (!mounted) return;
    setState(_resetMicButton);
  }

  void resultListener(final SpeechRecognitionResult result) {
    if (!mounted) return;
    setState(() {
      _resetMicButton();
      _resultText = result.recognizedWords;
      switch (context.read<LearnLogic>().checkAnswer(_resultText)) {
        case QuestionStatus.moreNeeded:
          _showResult(
            const Text(
              'More',
              style: TextStyle(fontSize: 112, color: Colors.green),
            ),
          );
          break;

        case QuestionStatus.correctOnce:
          _showResult(_rightOnceMark);
          _nextQuestion();
          break;

        case QuestionStatus.correctTwice:
          _showResult(_rightTwiceMark);
          _nextQuestion();
          break;

        case QuestionStatus.correctThrice:
          _showResult(_rightThriceMark);
          _nextQuestion();
          break;

        case QuestionStatus.cancelled:
          _showResult(_cancelledRightMark);
          _nextQuestion();
          break;

        case QuestionStatus.incorrect:
          _answerVisible = true;
          _showResult(_wrongMark);
          break;
      }
    });
  }

  void _fadeOut() {
    if (!mounted) return;
    setState(() {
      _showAnswerMark = false;
    });
  }

  void _showResult(final Widget newMark) {
    _showAnswerMark = true;
    _answerMark = newMark;
  }
}

class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    final learnLogic = context.watch<LearnLogic>();
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(bottom: 16),
                      child: Text('Progress'),
                    ),
                    Row(
                      children: [
                        Flexible(
                          child: LinearProgressIndicator(
                            value: learnLogic.progress,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (dialogContext) =>
                        QuestionInfoDialog(learnLogic: learnLogic),
                  );
                },
                child: const Padding(
                  padding: EdgeInsets.only(left: 16),
                  child: Icon(Icons.info, size: 32),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuestionInfoDialog extends StatelessWidget {
  final LearnLogic learnLogic;

  const QuestionInfoDialog({super.key, required this.learnLogic});

  @override
  Widget build(final BuildContext context) => AlertDialog(
    title: const Text('Practice Progress'),
    content: SingleChildScrollView(
      child: ListBody(
        children: [
          Text('Currently Testing: ${learnLogic.workingSet.length}'),
          const SizedBox(height: 8),
          Text('Got right once: ${learnLogic.rightOnce.length}'),
          const SizedBox(height: 8),
          Text('Got right twice: ${learnLogic.rightTwice.length}'),
          const SizedBox(height: 8),
          Text('Mastered: ${learnLogic.mastered.length}'),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () {
          learnLogic.resetProgress();
          Navigator.of(context).pop();
        },
        child: const Text('Reset Progress'),
      ),
      TextButton(
        onPressed: () {
          Navigator.of(context).pop();
        },
        child: const Text('OK'),
      ),
    ],
  );
}
