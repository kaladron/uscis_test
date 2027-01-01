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
import 'package:provider/provider.dart';
import 'package:uscis_test/screens/learnscreen.dart';
import 'package:uscis_test/screens/mainscreen.dart';
import 'package:uscis_test/state/prefs.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/screens/splashscreen.dart';
import 'package:uscis_test/screens/viewscreen.dart';
import 'package:uscis_test/services/link_launcher.dart';
import 'package:uscis_test/services/voice_service.dart';

void main() {
  final prefs = PrefsStorage();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: prefs),
        ChangeNotifierProvider(
          create: (_) => QuestionStorage(prefs),
          lazy: false,
        ),
        Provider<VoiceService>(create: (_) => PlatformVoiceService()),
        Provider<LinkLauncher>(create: (_) => LinkLauncher()),
      ],
      child: MaterialApp(
        title: 'USCIS Citizenship Test',
        initialRoute: SplashScreen.routeName,
        theme: ThemeData(),
        darkTheme: ThemeData.dark(),
        routes: {
          SplashScreen.routeName: (context) => const SplashScreen(),
          LearnScreen.routeName: (context) => const LearnScreen(),
          MainScreen.routeName: (context) => const MainScreen(),
          ViewScreen.routeName: (context) => const ViewScreen(),
        },
      ),
    ),
  );
}
