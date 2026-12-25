import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/feedback.dart';
import '../data/product_repository.dart';
import '../nutrition/grading.dart';
import 'services.dart';

/// Opens an email or a GitHub issue with the app version and, when given,
/// the product and what the app showed, already filled in.
Future<void> showFeedbackSheet(
  BuildContext context, {
  SavedProduct? product,
  GradeResult? result,
}) async {
  final version = Services.of(context).appVersion;
  final messenger = ScaffoldMessenger.of(context);

  Future<void> open(Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Exception {
      ok = false;
    }
    if (!ok) {
      await Clipboard.setData(
        ClipboardData(
          text: feedbackBody(
            appVersion: version,
            product: product,
            result: result,
          ),
        ),
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn\'t open an app for that. The details are copied: paste '
            'them in a message to $feedbackEmail.',
          ),
        ),
      );
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              product == null ? 'Send feedback' : 'Report a problem',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              product == null
                  ? 'Ideas, bugs, anything confusing.'
                  : 'The product and what the app showed are filled in. '
                        'A screenshot helps too.',
            ),
          ),
          ListTile(
            key: const Key('feedbackEmail'),
            leading: const Icon(Icons.email_outlined),
            title: const Text('By email'),
            onTap: () {
              Navigator.of(context).pop();
              open(
                feedbackEmailUri(
                  appVersion: version,
                  product: product,
                  result: result,
                ),
              );
            },
          ),
          ListTile(
            key: const Key('feedbackGithub'),
            leading: const Icon(Icons.bug_report_outlined),
            title: const Text('On GitHub'),
            subtitle: const Text('Needs a GitHub account'),
            onTap: () {
              Navigator.of(context).pop();
              open(
                githubIssueUri(
                  appVersion: version,
                  product: product,
                  result: result,
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
