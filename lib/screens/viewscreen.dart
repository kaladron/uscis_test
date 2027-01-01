// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uscis_test/data/question.dart';
import 'package:uscis_test/services/link_launcher.dart';

class ViewScreen extends StatelessWidget {
  static const routeName = '/questionlistscreen';

  const ViewScreen({super.key});

  // TODO(jeffbailey): Write a UI test that toggles the first and last star in
  // the list.
  @override
  Widget build(final BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('View')),
    body: SafeArea(
      top: false,
      child: ListView(
        children: [
          if (context.watch<QuestionStorage>().starredQuestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 8),
              child: Text(
                'Starred',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.left,
              ),
            ),
          ...context.watch<QuestionStorage>().starredQuestions.map(
            (e) => QuestionListItem(e.number, ValueKey('starred ${e.number}')),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 8),
            child: Text(
              'Questions',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          ...context.watch<QuestionStorage>().questions.keys.toList().map(
            (e) => QuestionListItem(e, ValueKey('questions $e')),
          ),
        ],
      ),
    ),
  );
}

class QuestionListItem extends StatelessWidget {
  final String _qnum;

  const QuestionListItem(this._qnum, Key key) : super(key: key);

  Widget _star(final BuildContext context) {
    final questionNumber = context
        .read<QuestionStorage>()
        .questions[_qnum]!
        .number;
    final starred = context.watch<QuestionStorage>().isStarred(questionNumber);
    return IconButton(
      tooltip: starred ? 'Remove star' : 'Star question',
      onPressed: () {
        context.read<QuestionStorage>().toggleStar(questionNumber);
      },
      icon: Icon(starred ? Icons.star : Icons.star_outline),
    );
  }

  @override
  Widget build(final BuildContext context) {
    final storage = context.watch<QuestionStorage>();
    final question = storage.questions[_qnum]!;
    return ExpansionTile(
      leading: _star(context),
      title: Text(question.question),
      expandedAlignment: Alignment.centerLeft,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...question.answers.map(
              (String value) => Padding(
                padding: const EdgeInsets.only(left: 32, bottom: 12, right: 8),
                child: Text('• $value'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 20, bottom: 8, right: 8),
              child: TextButton.icon(
                onPressed: () {
                  context.read<LinkLauncher>().reportQuestion(
                    questionNumber: question.number,
                    dataDate: storage.dataDate,
                  );
                },
                icon: const Icon(Icons.flag_outlined, size: 18),
                label: const Text('Report a problem with this question'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
