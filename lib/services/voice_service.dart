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

class PlatformVoiceService implements VoiceService {
  final SpeechToText _speech;
  final FlutterTts _tts;
  final Duration _postPermissionDelay;
  final Duration _retryDelay;
  final Future<void> Function() _waitForFrame;

  bool _initialized = false;
  Future<bool>? _initFuture;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  PlatformVoiceService({
    SpeechToText? speech,
    FlutterTts? tts,
    Duration postPermissionDelay = const Duration(milliseconds: 250),
    Duration retryDelay = const Duration(milliseconds: 200),
    Future<void> Function()? waitForFrame,
  }) : _speech = speech ?? SpeechToText(),
       _tts = tts ?? FlutterTts(),
       _postPermissionDelay = postPermissionDelay,
       _retryDelay = retryDelay,
       _waitForFrame =
           waitForFrame ?? (() => WidgetsBinding.instance.endOfFrame);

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

  void _handleStatus(String status) {
    _onStatus?.call(status);
  }

  void _handleError(SpeechRecognitionError error) {
    _onError?.call(error.errorMsg);
  }

  Future<void> _listenOnce(void Function(VoiceTranscript) onResult) {
    return _speech.listen(
      onResult: (SpeechRecognitionResult result) {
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
  }

  @override
  Future<bool> startListening({
    required void Function(VoiceTranscript transcript) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    _onStatus = onStatus;
    _onError = onError;

    final hadPermission = await _speech.hasPermission;
    final available = await _ensureInitialized();
    if (!available) return false;

    // Right after Android's RECORD_AUDIO permission dialog closes, the
    // Activity and SpeechRecognizer may still be resuming. Give the UI a frame
    // and brief settle delay before starting capture.
    if (!hadPermission) {
      await _waitForFrame();
      await Future<void>.delayed(_postPermissionDelay);
    }

    await _listenOnce(onResult);
    if (!_speech.isListening) {
      await Future<void>.delayed(_retryDelay);
      await _listenOnce(onResult);
    }
    return _speech.isListening;
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> speak(String text, {String locale = 'en-US'}) async {
    await _tts.setLanguage(locale);
    await _tts.speak(text);
  }

  @override
  Future<void> stopSpeaking() => _tts.stop();
}
