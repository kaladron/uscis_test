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
import 'package:uscis_test/services/link_launcher.dart';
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
    final prefs = context.watch<PrefsStorage>();
    final dataDate = context.watch<QuestionStorage>().dataDate;
    return Scaffold(
      appBar: AppBar(title: const Text('US Citizenship Exam Prep')),
      drawer: const DrawerMenu(),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (prefs.needsTestVersionPrompt) ...[
              _TestVersionUpgradeCard(prefs: prefs),
              const SizedBox(height: 8),
            ],
            if (prefs.needsDistrictConfirmation) ...[
              _DistrictConfirmCard(prefs: prefs),
              const SizedBox(height: 8),
            ],
            Card(
              child: InkWell(
                onTap: () {
                  Navigator.pushNamed(context, ViewScreen.routeName);
                },
                child: ListTile(
                  leading: const Icon(Icons.pageview),
                  title: const Text('Review Questions'),
                  subtitle: Text(
                    'Review the ${prefs.testVersion.yearLabel} exam questions.',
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
              title: Text(locationText(prefs.region, prefs.district)),
            ),
          ),
        ),
      ),
    );
  }
}

class _TestVersionUpgradeCard extends StatelessWidget {
  final PrefsStorage prefs;

  const _TestVersionUpgradeCard({required this.prefs});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Which test are you taking?',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'Applicants who filed Form N-400 on or after October 20, 2025 '
            'take the 2025 test (128 questions). Earlier filers take the '
            '2008 test (100 questions). Your existing 2008 progress is '
            'saved separately.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              ElevatedButton(
                onPressed: () =>
                    prefs.completeTestVersionPrompt(TestVersion.v2025),
                child: const Text('Use 2025 Test'),
              ),
              TextButton(
                onPressed: () =>
                    prefs.completeTestVersionPrompt(TestVersion.v2008),
                child: const Text('Keep 2008 Test'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _DistrictConfirmCard extends StatelessWidget {
  final PrefsStorage prefs;

  const _DistrictConfirmCard({required this.prefs});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Please re-confirm your district',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Redistricting can change congressional districts. Current '
            'selection: ${locationText(prefs.region, prefs.district)}.',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: () =>
                    context.read<LinkLauncher>().openFindRepresentative(),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Find on house.gov'),
              ),
              TextButton(
                onPressed: () => Scaffold.of(context).openDrawer(),
                child: const Text('Change'),
              ),
              ElevatedButton(
                onPressed: prefs.acknowledgeDistrictPrompt,
                child: const Text('Looks right'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
