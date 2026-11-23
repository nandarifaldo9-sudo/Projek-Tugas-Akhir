import 'package:flutter/material.dart' hide Text;

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';

void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required Future<String?> Function() onUndo,
}) {
  messenger.showSnackBar(
    SnackBar(
      content: Row(
        children: [
          Expanded(
            child: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(messenger.context).colorScheme.secondary,
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            onPressed: () async {
              messenger.hideCurrentSnackBar();
              final error = await onUndo();
              messenger.showSnackBar(
                SnackBar(content: Text(error ?? 'Perubahan berhasil dipulihkan.')),
              );
            },
            child: Text(tr('URUNGKAN')),
          ),
        ],
      ),
      duration: const Duration(seconds: 6),
      persist: false,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
  );
}
