import 'package:wrs_protocol/wrs_protocol.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../screens/dialogs.dart';
import 'qr_view.dart';

class CopyButton extends StatelessWidget {
  const CopyButton(this.link, {super.key});
  final GameLink link;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return OutlinedButton.icon(
      icon: const Icon(Icons.copy),
      label: Text(l.copyLink),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: '$link'));
        if (context.mounted) showMessage(context, l.copied);
      },
    );
  }
}

/// Shows the link to a seat, for another device or another person.
Future<void> shareTicket(BuildContext context, String title, GameLink link) =>
    showDialog<void>(
      context: context,
      builder: (context) {
        final l = AppLocalizations.of(context);
        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QrView('$link'),
              const SizedBox(height: 16),
              Text(l.ticketWarning),
              const SizedBox(height: 16),
              CopyButton(link),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l.close),
            ),
          ],
        );
      },
    );
