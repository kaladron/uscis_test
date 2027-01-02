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
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/widgets/drawer.dart';
import 'package:uscis_test/screens/learnscreen.dart';
import 'package:uscis_test/state/prefs.dart';
import 'package:uscis_test/screens/viewscreen.dart';

String locationText(String? region, String? district) {
  if (region == null) {
    return 'Location Not Selected';
  }

  if (district == null) {
    return region;
  }

  return '$region, $district';
}

class MainScreen extends StatelessWidget {
  static const routeName = '/';

  const MainScreen({super.key});

  @override
  Widget build(final BuildContext context) {
    final dataDate = context.watch<QuestionStorage>().dataDate;
    return Scaffold(
      appBar: AppBar(title: const Text('US Citizenship Exam Prep')),
      drawer: const DrawerMenu(),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: InkWell(
                onTap: () {
                  Navigator.pushNamed(context, ViewScreen.routeName);
                },
                child: ListTile(
                  leading: const Icon(Icons.pageview),
                  title: const Text('Review Questions'),
                  subtitle: Text(
                    'Review the '
                    '${context.watch<PrefsStorage>().testVersion.yearLabel} '
                    'exam questions.',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: InkWell(
                onTap: () {
                  Navigator.pushNamed(context, LearnScreen.routeName);
                },
                child: const ListTile(
                  leading: Icon(Icons.assignment),
                  title: Text('Practice Drills'),
                  subtitle: Text(
                    'Improve your knowledge with practice drills.',
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16, left: 4, right: 4),
              child: Text(
                'Independent study tool — not affiliated with USCIS or the U.S. '
                'government. Official materials: uscis.gov',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4, right: 4),
              child: Text(
                'Officials data as of $dataDate · verify at '
                'uscis.gov/citizenship/testupdates',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomAppBar(
        child: Builder(
          builder: (context) => InkWell(
            onTap: () => Scaffold.of(context).openDrawer(),
            child: ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(
                locationText(
                  context.watch<PrefsStorage>().region,
                  context.watch<PrefsStorage>().district,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
