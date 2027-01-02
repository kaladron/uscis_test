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

// Mastered Progress Bar
// Checkbox/Slider for reading question out loud when asking
// Button to clear mastering progress
// About

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flag/flag.dart';
import 'package:provider/provider.dart';
import 'package:uscis_test/state/prefs.dart';
import 'package:uscis_test/data/question.dart';

class DrawerMenu extends StatelessWidget {
  const DrawerMenu({super.key});

  @override
  Widget build(final BuildContext context) {
    final dataDate = context.watch<QuestionStorage>().dataDate;
    return Drawer(
      child: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Colors.blue),
              child: Flag.fromString('us'),
            ),
            ListTile(
              title: const Text('Select Test Version'),
              subtitle: DropdownButton<TestVersion>(
                isExpanded: true,
                value: context.watch<PrefsStorage>().testVersion,
                onChanged: (TestVersion? newValue) {
                  if (newValue != null) {
                    context.read<PrefsStorage>().testVersion = newValue;
                  }
                },
                items: TestVersion.values
                    .map(
                      (version) => DropdownMenuItem(
                        value: version,
                        child: Text(version.displayLabel),
                      ),
                    )
                    .toList(),
              ),
            ),
            SwitchListTile(
              title: const Text('Show only 65+ Questions'),
              value: context.watch<PrefsStorage>().over65Only,
              onChanged: (newValue) {
                context.read<PrefsStorage>().over65Only = newValue;
              },
            ),
            ListTile(
              title: const Text('Select Region'),
              subtitle: DropdownButton(
                isExpanded: true,
                value:
                    context.read<QuestionStorage>().states.contains(
                      context.watch<PrefsStorage>().region,
                    )
                    ? context.watch<PrefsStorage>().region
                    : null,
                onChanged: (String? newValue) {
                  context.read<PrefsStorage>().region = newValue;
                  final districts = context.read<QuestionStorage>().districts;
                  context.read<PrefsStorage>().district = districts.isNotEmpty
                      ? districts.first
                      : null;
                },
                items: context
                    .read<QuestionStorage>()
                    .states
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
              ),
            ),
            ListTile(
              title: const Text('Select District'),
              subtitle: DropdownButton(
                isExpanded: true,
                value:
                    context.read<QuestionStorage>().districts.contains(
                      context.watch<PrefsStorage>().district,
                    )
                    ? context.watch<PrefsStorage>().district
                    : null,
                onChanged: (String? newValue) {
                  context.read<PrefsStorage>().district = newValue;
                },
                items: context
                    .read<QuestionStorage>()
                    .districts
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
              ),
            ),
            AboutListTile(
              applicationName: 'US Citizenship Test',
              aboutBoxChildren: [
                const Text(
                  'Disclaimer: This app is an independent study tool and is not '
                  'affiliated with, endorsed by, or representing U.S. Citizenship '
                  'and Immigration Services (USCIS) or the U.S. government.',
                ),
                const SizedBox(height: 12),
                Text('Officials data as of $dataDate.'),
                const SizedBox(height: 12),
                const Text(
                  'Official study materials and government sources:\n'
                  '• USCIS Civics Test & Updates: '
                  'https://www.uscis.gov/citizenship/find-study-materials-and-resources\n'
                  '• U.S. House of Representatives: https://clerk.house.gov\n'
                  '• U.S. Senate: https://www.senate.gov',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Icons made by Freepik (https://www.flaticon.com/authors/freepik) from www.flaticon.com',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
