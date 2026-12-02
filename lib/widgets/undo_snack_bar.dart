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
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(message),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(messenger.context)
                    .colorScheme
                    .secondary,
                minimumSize: const Size(88, 40),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              onPressed: () async {
                messenger.hideCurrentSnackBar();
                final error = await onUndo();
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(error ?? 'Perubahan berhasil dipulihkan.'),
                  ),
                );
              },
              child: Text(tr('URUNGKAN')),
            ),
          ),
        ],
      ),
      duration: const Duration(seconds: 6),
      persist: false,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    ),
  );
}
