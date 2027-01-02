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

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/matching/questionchecker.dart';
import 'package:uscis_test/services/link_launcher.dart';
import 'package:uscis_test/services/voice_service.dart';
import 'package:uscis_test/state/learnlogic.dart';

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
  late VoiceService _voiceService;
  Object? _listenRequest;
  final _typedController = TextEditingController();

  var _showAnswerMark = false;
  var _answerMark = _wrongMark;

  Color _micButtonBackground = Colors.red;
  Color _micButtonForeground = Colors.white;

  var _resultText = '';
  var _lastWasTyped = false;

  var _answerVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _voiceService = context.read<VoiceService>();
  }

  @override
  void dispose() {
    _typedController.dispose();
    _voiceService.stopListening();
    _voiceService.stopSpeaking();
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
      body: SafeArea(
        top: false,
        child: learnLogic.isComplete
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
                              semanticLabel: 'Tap mic to answer',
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
                      if (!_answerVisible) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const ValueKey('typed-answer-field'),
                                  controller: _typedController,
                                  decoration: const InputDecoration(
                                    labelText: 'Or type your answer',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  textInputAction: TextInputAction.done,
                                  onSubmitted: (_) => _submitTypedAnswer(),
                                ),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                key: const ValueKey('typed-answer-submit'),
                                onPressed: _submitTypedAnswer,
                                child: const Text('Check'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        ElevatedButton(
                          onPressed: _showAnswer,
                          child: const Text('Show Answer'),
                        ),
                        const Spacer(),
                      ],
                      if (_answerVisible) ...[
                        ElevatedButton(
                          onPressed: _nextQuestion,
                          child: const Text('Next Question'),
                        ),
                        Expanded(child: incorrectAnswer()),
                      ],
                      const ProgressCard(),
                    ],
                  ),
                ],
              ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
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
                            if (_resultText != '')
                              Text(
                                '${_lastWasTyped ? 'You answered' : 'I heard'}: '
                                '$_resultText',
                              ),
                            for (var i in question.answers) Text('• $i'),
                          ],
                        ),
                      ),
                      Flexible(
                        flex: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Tooltip(
                            message: 'Listen to official answers',
                            child: ElevatedButton(
                              onPressed: _speakAnswers,
                              child: const Icon(
                                Icons.play_circle_filled_rounded,
                                size: 32,
                                semanticLabel: 'Listen to official answers',
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                context.read<LinkLauncher>().reportQuestion(
                  questionNumber: question.number,
                  dataDate: context.read<QuestionStorage>().dataDate,
                );
              },
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: const Text('Report a problem'),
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
    final question = context.read<LearnLogic>().currentQuestion;
    if (question == null) return;
    final spokenAnswers = question.answers.join('.  ');
    await _voiceService.speak(spokenAnswers, locale: 'en-US');
  }

  void _stopActiveListening() {
    _listenRequest = null;
    unawaited(_voiceService.stopListening());
  }

  void _resetQuestionState() {
    _answerVisible = false;
    _resultText = '';
    _lastWasTyped = false;
    _typedController.clear();
    _resetMicButton();
  }

  void _nextQuestion() {
    _stopActiveListening();
    _resetQuestionState();
    context.read<LearnLogic>().nextQuestion();
  }

  void _showAnswer() {
    _stopActiveListening();
    context.read<LearnLogic>().cancelQuestion();
    setState(() {
      _answerVisible = true;
    });
  }

  Future<void> startListening() async {
    final request = Object();
    _listenRequest = request;
    final listening = await _voiceService.startListening(
      onResult: _onTranscript,
      onStatus: _onSpeechStatus,
      onError: _onSpeechError,
    );

    if (!mounted || !identical(request, _listenRequest)) return;
    if (!listening) {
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
  }

  void _onSpeechStatus(String status) {
    debugPrint('speech status: $status');
    if (status == 'notListening' || status == 'done') {
      if (!mounted) return;
      setState(_resetMicButton);
    }
  }

  void _onSpeechError(String error) {
    debugPrint(error);
    if (!mounted) return;
    setState(_resetMicButton);
  }

  void _submitTypedAnswer() {
    final text = _typedController.text.trim();
    if (text.isEmpty) return;
    _stopActiveListening();
    _typedController.clear();
    final status = context.read<LearnLogic>().checkAnswer(text);
    _applyStatusResult(text, status, isTyped: true);
  }

  void _onTranscript(final VoiceTranscript transcript) {
    if (!mounted || !transcript.isFinal) return;
    _stopActiveListening();
    final status = context.read<LearnLogic>().checkTranscript(
      transcript.primary,
      alternates: transcript.alternates,
    );
    _applyStatusResult(transcript.primary, status, isTyped: false);
  }

  void _applyStatusResult(
    String input,
    QuestionStatus status, {
    required bool isTyped,
  }) {
    setState(() {
      _resetMicButton();
      _resultText = input;
      _lastWasTyped = isTyped;
      switch (status) {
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
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: IconButton(
                  tooltip: 'View practice progress',
                  iconSize: 32,
                  onPressed: () {
                    showDialog(
                      context: context,
                      builder: (dialogContext) =>
                          QuestionInfoDialog(learnLogic: learnLogic),
                    );
                  },
                  icon: const Icon(Icons.info),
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
