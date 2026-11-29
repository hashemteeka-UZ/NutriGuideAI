import 'package:flutter/material.dart';

import '../../../core/l10n/app_localizations.dart';

/// The one consent screen for photos, voice and chat.
class AiConsentScreen extends StatelessWidget {
  const AiConsentScreen({
    required this.onAccept,
    required this.onLater,
    super.key,
  });

  final VoidCallback onAccept;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final points = <String>[
      l10n.aiConsentGemini,
      l10n.aiConsentReviewers,
      l10n.aiConsentNever,
      l10n.aiConsentNotMedical,
      l10n.aiConsentAdults,
    ];
    return ListView(
      key: const Key('ai-consent'),
      padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 20, 24),
      children: <Widget>[
        Text(
          l10n.aiConsentTitle,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        for (final point in points) ...<Widget>[
          Text(point, style: const TextStyle(fontSize: 16, height: 1.4)),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
        FilledButton(
          key: const Key('ai-consent-accept'),
          style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: onAccept,
          child: Text(l10n.visionConsentAccept),
        ),
        TextButton(
          key: const Key('ai-consent-later'),
          onPressed: onLater,
          child: Text(l10n.aiConsentLater),
        ),
      ],
    );
  }
}
