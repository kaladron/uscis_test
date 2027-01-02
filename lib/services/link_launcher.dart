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

import 'package:url_launcher/url_launcher.dart';

const reportEmailAddress = 'jbailey@raspberryginger.com';
final Uri findRepresentativeUri = Uri.parse(
  'https://www.house.gov/representatives/find-your-representative',
);
const appVersionDisplay = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: 'dev',
);

/// Builds a `mailto:` URI pre-filled with question metadata for reporting an
/// error, using percent-encoding (`%20` rather than `+`) for mail client
/// compatibility.
Uri buildReportQuestionUri({
  required String questionNumber,
  required String dataDate,
  String appVersion = appVersionDisplay,
}) {
  final subject = 'USCIS Test App: Question #$questionNumber issue';
  final body = [
    'Question #: $questionNumber',
    'App version: $appVersion',
    'Officials data date: $dataDate',
    '',
    'Please describe the issue:',
    '',
  ].join('\n');

  final encodedSubject = Uri.encodeComponent(subject);
  final encodedBody = Uri.encodeComponent(body);
  return Uri.parse(
    'mailto:$reportEmailAddress?subject=$encodedSubject&body=$encodedBody',
  );
}

typedef UriLauncher = Future<bool> Function(Uri uri);

/// Launches external links and `mailto:` intents via the platform handler so
/// the app itself never opens a network socket.
class LinkLauncher {
  final UriLauncher _launcher;

  LinkLauncher({UriLauncher? launcher})
    : _launcher = launcher ?? _defaultLaunch;

  static Future<bool> _defaultLaunch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  Future<bool> open(Uri uri) => _launcher(uri);

  Future<bool> openFindRepresentative() => open(findRepresentativeUri);

  Future<bool> reportQuestion({
    required String questionNumber,
    required String dataDate,
    String appVersion = appVersionDisplay,
  }) => open(
    buildReportQuestionUri(
      questionNumber: questionNumber,
      dataDate: dataDate,
      appVersion: appVersion,
    ),
  );
}
