import 'package:material_ui/material_ui.dart';

import '../data/ledger_repository.dart';
import 'entry_editor.dart';

/// Callbacks capture the root messenger/repository, not a closed sheet's state.
Future<void> undoSavedEntry(
  ScaffoldMessengerState messenger,
  LedgerRepository repository,
  String id,
) async {
  try {
    await repository.delete(id);
    if (messenger.mounted) {
      messenger.showSnackBar(const SnackBar(content: Text('Entry undone')));
    }
  } catch (_) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: const Text('Could not undo. Try again.'),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => undoSavedEntry(messenger, repository, id),
          ),
        ),
      );
    }
  }
}

Future<void> editSavedEntry(
  BuildContext routeContext,
  LedgerRepository repository,
  String id,
) async {
  try {
    final data = await repository.watch().first;
    final entry = data.entries.where((e) => e.id == id).firstOrNull;
    if (routeContext.mounted && entry != null) {
      await showEntryEditor(routeContext, data, entry: entry);
    }
  } catch (_) {
    if (routeContext.mounted) {
      ScaffoldMessenger.of(routeContext).showSnackBar(
        const SnackBar(content: Text('Could not open this entry.')),
      );
    }
  }
}
