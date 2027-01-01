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

import 'package:uscis_test/services/voice_service.dart';

class FakeVoiceService implements VoiceService {
  bool nextStartResult = true;
  bool _listening = false;

  int startListeningCount = 0;
  int stopListeningCount = 0;
  int stopSpeakingCount = 0;
  final List<(String, String)> spoken = [];

  void Function(VoiceTranscript transcript)? _onResult;
  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  @override
  bool get isListening => _listening;

  @override
  Future<bool> startListening({
    required void Function(VoiceTranscript transcript) onResult,
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    startListeningCount++;
    _onResult = onResult;
    _onStatus = onStatus;
    _onError = onError;
    _listening = nextStartResult;
    return nextStartResult;
  }

  void emitTranscript(VoiceTranscript transcript) {
    _listening = false;
    _onResult?.call(transcript);
  }

  void emitStatus(String status) {
    if (status == 'notListening' || status == 'done') {
      _listening = false;
    }
    _onStatus?.call(status);
  }

  void emitError(String error) {
    _listening = false;
    _onError?.call(error);
  }

  @override
  Future<void> stopListening() async {
    stopListeningCount++;
    _listening = false;
    _onResult = null;
    _onStatus = null;
    _onError = null;
  }

  @override
  Future<void> speak(String text, {String locale = 'en-US'}) async {
    spoken.add((text, locale));
  }

  @override
  Future<void> stopSpeaking() async {
    stopSpeakingCount++;
  }
}
