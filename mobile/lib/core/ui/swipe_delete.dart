import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// Swipe a row toward the start side to delete it (right to left in English,
/// left to right in Arabic). The red background names the action. Pair it
/// with [deleteWithUndo] so a slip of the finger costs nothing.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete({
    required this.itemKey,
    required this.label,
    required this.onDismissed,
    required this.child,
    super.key,
  });

  final String itemKey;
  final String label;
  final VoidCallback onDismissed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Dismissible(
      key: ValueKey<String>('swipe-$itemKey'),
      direction: DismissDirection.endToStart,
      dismissThresholds: const <DismissDirection, double>{
        DismissDirection.endToStart: 0.35,
      },
      onDismissed: (_) {
        unawaited(HapticFeedback.mediumImpact());
        onDismissed();
      },
      background: const SizedBox.shrink(),
      secondaryBackground: Container(
        decoration: BoxDecoration(
          color: colors.danger,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsetsDirectional.only(end: 20),
        alignment: AlignmentDirectional.centerEnd,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.delete_outline_rounded, color: Colors.white),
          ],
        ),
      ),
      child: child,
    );
  }
}

/// Shows "[message] · undo" for four seconds. [onCommit] runs only when the
/// bar closes without undo (timeout, a newer bar, or a swipe away); [onUndo]
/// runs instead when the user taps undo. Callers hide the row meanwhile.
void deleteWithUndo({
  required ScaffoldMessengerState messenger,
  required String message,
  required String undoLabel,
  required VoidCallback onUndo,
  required Future<void> Function() onCommit,
}) {
  messenger.hideCurrentSnackBar();
  final bar = messenger.showSnackBar(
    SnackBar(
      key: const Key('undo-bar'),
      content: Text(message),
      persist: false,
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        key: const Key('undo-action'),
        label: undoLabel,
        onPressed: () {},
      ),
    ),
  );
  unawaited(
    bar.closed.then((SnackBarClosedReason reason) {
      if (reason == SnackBarClosedReason.action) {
        onUndo();
      } else {
        unawaited(onCommit());
      }
    }),
  );
}
