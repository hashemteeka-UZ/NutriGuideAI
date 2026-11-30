import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';
import '../data/assistant_history_store.dart';

/// Past conversations stored on the device.
class AssistantHistoryView extends StatelessWidget {
  const AssistantHistoryView({
    required this.conversations,
    required this.onOpen,
    required this.onDelete,
    required this.onDeleteAll,
    super.key,
  });

  final List<ConversationSummary> conversations;
  final ValueChanged<int> onOpen;
  final ValueChanged<int> onDelete;
  final VoidCallback onDeleteAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: ListView(
        key: const Key('assistant-history-screen'),
        children: <Widget>[
          ListTile(
            title: Text(l10n.assistantHistory),
            trailing: TextButton(
              key: const Key('assistant-delete-all'),
              onPressed: conversations.isEmpty ? null : onDeleteAll,
              child: Text(l10n.assistantDeleteAll),
            ),
          ),
          for (var i = 0; i < conversations.length; i++)
            ListTile(
              key: Key('history-$i'),
              title: Text(conversations[i].title),
              onTap: () => onOpen(conversations[i].id),
              trailing: IconButton(
                key: Key('history-delete-$i'),
                onPressed: () => onDelete(conversations[i].id),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
        ],
      ),
    );
  }
}
