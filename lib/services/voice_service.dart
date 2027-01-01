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

import 'package:flutter/widgets.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

@immutable
class VoiceTranscript {
  final String primary;
  final List<String> alternates;
  final bool isFinal;

  const VoiceTranscript({
    required this.primary,
    this.alternates = const [],
    this.isFinal = true,
  });
}

abstract class VoiceService {
  bool get isListening;

  Future<bool> startListening({
    required void Function(VoiceTranscript transcript) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  });

  Future<void> stopListening();

  Future<void> speak(String text, {String locale = 'en-US'});

  Future<void> stopSpeaking();
}

class _ResumeObserver with WidgetsBindingObserver {
  final VoidCallback onResumed;

  _ResumeObserver(this.onResumed);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      onResumed();
    }
  }
}

Future<void> _defaultWaitForResumed(Duration timeout) async {
  final binding = WidgetsBinding.instance;
  final state = binding.lifecycleState;
  if (state != null && state != AppLifecycleState.resumed) {
    final resumed = Completer<void>();
    final observer = _ResumeObserver(() {
      if (!resumed.isCompleted) resumed.complete();
    });
    binding.addObserver(observer);
    try {
      await resumed.future.timeout(timeout, onTimeout: () {});
    } finally {
      binding.removeObserver(observer);
    }
  }
  await binding.endOfFrame;
}

class PlatformVoiceService implements VoiceService {
  final SpeechToText _speech;
  final FlutterTts _tts;
  final Duration _listenStartTimeout;
  final Future<void> Function() _waitForResumed;

  bool _initialized = false;
  Future<bool>? _initFuture;
  Object? _activeSession;
  Completer<bool>? _listenStarted;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  PlatformVoiceService({
    SpeechToText? speech,
    FlutterTts? tts,
    Duration listenStartTimeout = const Duration(milliseconds: 350),
    Duration resumeTimeout = const Duration(milliseconds: 500),
    Future<void> Function()? waitForResumed,
  }) : _speech = speech ?? SpeechToText(),
       _tts = tts ?? FlutterTts(),
       _listenStartTimeout = listenStartTimeout,
       _waitForResumed =
           waitForResumed ?? (() => _defaultWaitForResumed(resumeTimeout));

  @override
  bool get isListening => _speech.isListening;

  Future<bool> _ensureInitialized() async {
    if (_initialized) return true;
    final inFlight = _initFuture;
    if (inFlight != null) return inFlight;

    final future = _speech.initialize(
      debugLogging: false,
      onError: _handleError,
      onStatus: _handleStatus,
      options: [SpeechToText.androidNoBluetooth],
    );
    _initFuture = future;
    final available = await future;
    if (available) {
      _initialized = true;
    } else {
      _initFuture = null;
    }
    return available;
  }

  void _completeListenStart(bool started) {
    final completer = _listenStarted;
    if (completer != null && !completer.isCompleted) {
      completer.complete(started);
    }
  }

  void _handleStatus(String status) {
    if (_activeSession == null) return;
    if (status == 'listening') {
      _completeListenStart(true);
    }
    _onStatus?.call(status);
  }

  void _handleError(SpeechRecognitionError error) {
    if (_activeSession == null) return;
    _completeListenStart(false);
    _onError?.call(error.errorMsg);
  }

  Future<bool> _prepareListening(Object session) async {
    if (_speech.isListening) {
      await _speech.stop();
      if (!identical(session, _activeSession)) return false;
    }

    final hadPermission = await _speech.hasPermission;
    final available = await _ensureInitialized();
    if (!available || !identical(session, _activeSession)) return false;

    // Wait for Android to finish resuming after the RECORD_AUDIO permission
    // dialog closes before starting recognition.
    if (!hadPermission) {
      await _waitForResumed();
    }
    return identical(session, _activeSession);
  }

  Future<bool> _attemptListen(
    Object session,
    void Function(VoiceTranscript transcript) onResult,
  ) async {
    final started = Completer<bool>();
    _listenStarted = started;

    await _speech.listen(
      onResult: (SpeechRecognitionResult result) {
        if (!identical(session, _activeSession)) return;
        _completeListenStart(true);
        onResult(
          VoiceTranscript(
            primary: result.recognizedWords,
            alternates: [
              for (final alt in result.alternates) alt.recognizedWords,
            ],
            isFinal: result.finalResult,
          ),
        );
      },
      listenOptions: SpeechListenOptions(
        listenFor: const Duration(seconds: 5),
        pauseFor: const Duration(seconds: 5),
        partialResults: false,
        cancelOnError: true,
        listenMode: ListenMode.confirmation,
      ),
    );

    if (!identical(session, _activeSession)) return false;
    if (_speech.isListening) {
      _completeListenStart(true);
      return true;
    }
    return started.future.timeout(_listenStartTimeout, onTimeout: () => false);
  }

  @override
  Future<bool> startListening({
    required void Function(VoiceTranscript transcript) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    final session = Object();
    _activeSession = session;
    _completeListenStart(false);
    _onStatus = onStatus;
    _onError = onError;

    if (!await _prepareListening(session)) return false;
    if (await _attemptListen(session, onResult)) return true;
    if (!identical(session, _activeSession)) return false;
    return _attemptListen(session, onResult);
  }

  @override
  Future<void> stopListening() {
    _activeSession = null;
    _onStatus = null;
    _onError = null;
    _completeListenStart(false);
    return _speech.stop();
  }

  @override
  Future<void> speak(String text, {String locale = 'en-US'}) async {
    await _tts.setLanguage(locale);
    await _tts.speak(text);
  }

  @override
  Future<void> stopSpeaking() => _tts.stop();
}
