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

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/screens/learnscreen.dart';
import 'package:uscis_test/services/voice_service.dart';
import 'package:uscis_test/state/prefs.dart';

import 'helpers/fake_voice_service.dart';

class _StubSpeechToText implements SpeechToText {
  bool permission = false;
  bool initResult = true;
  int initCalls = 0;
  int listenCalls = 0;
  int stopCalls = 0;
  bool _listening = false;
  List<bool> listenSequence = [];
  void Function()? onListenCalled;

  SpeechErrorListener? onError;
  SpeechStatusListener? onStatus;
  SpeechResultListener? onResult;
  List<SpeechConfigOption>? initOptions;

  @override
  Future<bool> get hasPermission async => permission;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> initialize({
    SpeechErrorListener? onError,
    SpeechStatusListener? onStatus,
    debugLogging = false,
    Duration finalTimeout = SpeechToText.defaultFinalTimeout,
    List<SpeechConfigOption>? options,
  }) async {
    initCalls++;
    initOptions = options;
    this.onError = onError;
    this.onStatus = onStatus;
    if (initResult) permission = true;
    return initResult;
  }

  @override
  Future listen({
    SpeechResultListener? onResult,
    Duration? listenFor,
    Duration? pauseFor,
    String? localeId,
    SpeechSoundLevelChange? onSoundLevelChange,
    cancelOnError = false,
    partialResults = true,
    onDevice = false,
    ListenMode listenMode = ListenMode.confirmation,
    sampleRate = 0,
    SpeechListenOptions? listenOptions,
  }) async {
    listenCalls++;
    this.onResult = onResult;
    if (listenSequence.isNotEmpty) {
      _listening = listenSequence.removeAt(0);
    } else {
      _listening = true;
    }
    onListenCalled?.call();
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    _listening = false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubFlutterTts implements FlutterTts {
  final List<String> languages = [];
  final List<String> spoken = [];
  int stopCalls = 0;

  @override
  Future<dynamic> setLanguage(String language) async {
    languages.add(language);
    return 1;
  }

  @override
  Future<dynamic> speak(String text, {bool focus = false}) async {
    spoken.add(text);
    return 1;
  }

  @override
  Future<dynamic> stop() async {
    stopCalls++;
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<Widget> _buildLearnScreen(FakeVoiceService voice) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = PrefsStorage();
  await prefs.initState();
  final storage = QuestionStorage(prefs)..initState();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: prefs),
      ChangeNotifierProvider.value(value: storage),
      Provider<VoiceService>.value(value: voice),
    ],
    child: const MaterialApp(home: LearnScreen()),
  );
}

void main() {
  group('PlatformVoiceService', () {
    test(
      'waits for resume and retries once only when listening never starts',
      () async {
        final speech = _StubSpeechToText()
          ..permission = false
          ..listenSequence = [false, true];
        final tts = _StubFlutterTts();
        var resumeWaits = 0;

        final service = PlatformVoiceService(
          speech: speech,
          tts: tts,
          listenStartTimeout: const Duration(milliseconds: 10),
          waitForResumed: () async => resumeWaits++,
        );

        VoiceTranscript? received;
        String? lastStatus;
        String? lastError;

        final started = await service.startListening(
          onResult: (t) => received = t,
          onStatus: (s) => lastStatus = s,
          onError: (e) => lastError = e,
        );

        expect(started, isTrue);
        expect(service.isListening, isTrue);
        expect(speech.initCalls, 1);
        expect(speech.initOptions, [SpeechToText.androidNoBluetooth]);
        expect(resumeWaits, 1);
        expect(speech.listenCalls, 2);

        speech.onResult!(
          SpeechRecognitionResult([
            SpeechRecognitionWords('new yor', null, 0.8),
            SpeechRecognitionWords('new york', null, 0.7),
          ], 1),
        );
        expect(received?.primary, 'new yor');
        expect(received?.alternates, ['new yor', 'new york']);

        speech.onStatus!('listening');
        speech.onError!(SpeechRecognitionError('error_no_match', false));
        expect(lastStatus, 'listening');
        expect(lastError, 'error_no_match');

        // Second tap stops active session and reuses cached initialization.
        await service.startListening(onResult: (_) {});
        expect(speech.initCalls, 1);
        expect(resumeWaits, 1);
        expect(speech.stopCalls, 1);

        await service.stopListening();
        expect(speech.stopCalls, 2);

        await service.speak('Hello', locale: 'en-US');
        expect(tts.languages, ['en-US']);
        expect(tts.spoken, ['Hello']);

        await service.stopSpeaking();
        expect(tts.stopCalls, 1);
      },
    );

    test('resolves on async listening status without retrying', () async {
      final speech = _StubSpeechToText()
        ..permission = true
        ..listenSequence = [false];
      speech.onListenCalled = () {
        scheduleMicrotask(() => speech.onStatus?.call('listening'));
      };

      final service = PlatformVoiceService(
        speech: speech,
        tts: _StubFlutterTts(),
        listenStartTimeout: const Duration(milliseconds: 200),
        waitForResumed: () async {},
      );

      final started = await service.startListening(onResult: (_) {});
      expect(started, isTrue);
      expect(speech.listenCalls, 1);
    });

    test(
      'stopListening cancels startup retry and drops stale callbacks',
      () async {
        final speech = _StubSpeechToText()
          ..permission = true
          ..listenSequence = [false];
        final service = PlatformVoiceService(
          speech: speech,
          tts: _StubFlutterTts(),
          listenStartTimeout: const Duration(milliseconds: 200),
          waitForResumed: () async {},
        );

        var resultCount = 0;
        var statusCount = 0;
        var errorCount = 0;

        final startFuture = service.startListening(
          onResult: (_) => resultCount++,
          onStatus: (_) => statusCount++,
          onError: (_) => errorCount++,
        );

        // Allow _prepareListening and _speech.listen to run before stopping.
        await Future<void>.delayed(Duration.zero);
        await service.stopListening();

        expect(await startFuture, isFalse);
        expect(speech.listenCalls, 1);

        // Late callbacks from the stopped session must be ignored.
        speech.onResult?.call(
          SpeechRecognitionResult([
            SpeechRecognitionWords('stale', null, 0.9),
          ], 1),
        );
        speech.onStatus?.call('listening');
        speech.onError?.call(SpeechRecognitionError('error_no_match', false));

        expect(resultCount, 0);
        expect(statusCount, 0);
        expect(errorCount, 0);
      },
    );

    test('returns false when initialize fails and allows retry', () async {
      final speech = _StubSpeechToText()..initResult = false;
      final service = PlatformVoiceService(
        speech: speech,
        tts: _StubFlutterTts(),
        listenStartTimeout: const Duration(milliseconds: 10),
        waitForResumed: () async {},
      );

      expect(await service.startListening(onResult: (_) {}), isFalse);
      expect(speech.initCalls, 1);

      speech.initResult = true;
      expect(await service.startListening(onResult: (_) {}), isTrue);
      expect(speech.initCalls, 2);
    });
  });

  group('LearnScreen with FakeVoiceService', () {
    testWidgets('shows snackbar when speech is unavailable', (tester) async {
      final voice = FakeVoiceService()..nextStartResult = false;
      await tester.pumpWidget(await _buildLearnScreen(voice));

      await tester.tap(find.byIcon(Icons.mic_none_outlined));
      await tester.pumpAndSettle();

      expect(voice.startListeningCount, 1);
      expect(
        find.text(
          'Speech recognition is unavailable. Check microphone permission.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'ignores partial transcripts and stops listening on final transcript',
      (tester) async {
        final voice = FakeVoiceService();
        await tester.pumpWidget(await _buildLearnScreen(voice));

        await tester.tap(find.byIcon(Icons.mic_none_outlined));
        await tester.pump();
        expect(voice.isListening, isTrue);

        // Partial transcript must not advance or close the session early.
        voice.emitTranscript(
          const VoiceTranscript(primary: 'partial noise', isFinal: false),
        );
        await tester.pump();
        expect(find.text('I heard: partial noise'), findsNothing);
        expect(find.text('Next Question'), findsNothing);
        expect(voice.stopListeningCount, 0);

        voice.emitTranscript(
          const VoiceTranscript(
            primary: 'totally wrong answer',
            alternates: ['totally wrong answer'],
            isFinal: true,
          ),
        );
        await tester.pumpAndSettle();

        expect(voice.isListening, isFalse);
        expect(voice.stopListeningCount, greaterThanOrEqualTo(1));
        expect(find.text('I heard: totally wrong answer'), findsOneWidget);
        expect(find.text('Next Question'), findsOneWidget);
      },
    );

    testWidgets('stops listening when Show Answer is tapped', (tester) async {
      final voice = FakeVoiceService();
      await tester.pumpWidget(await _buildLearnScreen(voice));

      await tester.tap(find.byIcon(Icons.mic_none_outlined));
      await tester.pump();
      expect(voice.isListening, isTrue);

      await tester.tap(find.text('Show Answer'));
      await tester.pumpAndSettle();

      expect(voice.isListening, isFalse);
      expect(voice.stopListeningCount, 1);
    });
  });
}
