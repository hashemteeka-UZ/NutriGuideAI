import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';

/// Past conversations stored on the device. Titles only.
class AssistantHistoryView extends StatelessWidget {
  const AssistantHistoryView({
    required this.titles,
    required this.onDelete,
    required this.onDeleteAll,
    super.key,
  });

  final List<String> titles;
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
              onPressed: titles.isEmpty ? null : onDeleteAll,
              child: Text(l10n.assistantDeleteAll),
            ),
          ),
          for (var i = 0; i < titles.length; i++)
            ListTile(
              key: Key('history-$i'),
              title: Text(titles[i]),
              trailing: IconButton(
                key: Key('history-delete-$i'),
                onPressed: () => onDelete(i),
                icon: const Icon(Icons.delete_outline),
              ),
            ),
        ],
      ),
    );
  }
}
