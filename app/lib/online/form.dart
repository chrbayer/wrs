import 'package:wrs_protocol/client.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'legal_screen.dart';
import 'online_store.dart';

/// The frame of both online forms: a title, fields and one button.
class OnlineForm extends StatelessWidget {
  const OnlineForm({
    super.key,
    required this.title,
    required this.action,
    required this.busy,
    required this.onSubmit,
    required this.children,
  });

  final String title;
  final String action;
  final bool busy;
  final VoidCallback onSubmit;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          // All fields stay alive, so a missing one can be scrolled to.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...children,
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: busy ? null : onSubmit,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                  ),
                  child: busy
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : Text(action),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Which server to play on. Few ever change it, so it is only a line of text
/// until they want to.
class ServerField extends StatefulWidget {
  const ServerField(this.controller, {super.key, this.isMissing = false});
  final TextEditingController controller;

  /// Whether to ask for it.
  final bool isMissing;

  @override
  State<ServerField> createState() => _ServerFieldState();
}

class _ServerFieldState extends State<ServerField> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final text = widget.controller.text;
        final server = serverAddress(text);
        final legal = Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: server == null
                ? null
                : () => LegalScreen.open(context, server),
            child: Text(l.legal),
          ),
        );
        // Without one, there is nothing to show.
        if (!_editing && server != null) {
          return Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.dns_outlined),
                title: Text(
                  server == OnlineStore.publicServer
                      ? l.serverPublic
                      : l.server,
                ),
                subtitle: Text(
                  // Without encryption, that should be seen.
                  !server.isScheme('https')
                      ? text
                      : '${server.authority}${server.path == '/' ? '' : server.path}',
                ),
                trailing: TextButton(
                  onPressed: () => setState(() => _editing = true),
                  child: Text(l.serverChange),
                ),
              ),
              legal,
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            children: [
              TextField(
                controller: widget.controller,
                keyboardType: TextInputType.url,
                // Stays a field while the address is being typed.
                onTap: () => _editing = true,
                onChanged: (_) => _editing = true,
                autocorrect: false,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  labelText: l.server,
                  hintText: l.serverHint,
                  errorText: widget.isMissing && server == null
                      ? l.serverInvalid
                      : null,
                ),
              ),
              legal,
            ],
          ),
        );
      },
    );
  }
}

/// Leads to a field that still has to be filled in.
void askFor(FocusNode field) {
  field.requestFocus();
  if (field.context case final context?) {
    Scrollable.ensureVisible(
      context,
      alignment: 0.3,
      duration: const Duration(milliseconds: 250),
    );
  }
}

class NameField extends StatelessWidget {
  const NameField(
    this.controller, {
    super.key,
    required this.focusNode,
    required this.isMissing,
  });
  final TextEditingController controller;
  final FocusNode focusNode;

  /// Whether to ask for it.
  final bool isMissing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      maxLength: 20,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        counterText: '',
        border: const OutlineInputBorder(),
        labelText: AppLocalizations.of(context).yourName,
        errorText: isMissing ? AppLocalizations.of(context).nameMissing : null,
      ),
    ),
  );
}
