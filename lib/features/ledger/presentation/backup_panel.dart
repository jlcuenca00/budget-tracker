import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../data/backup_repository.dart';

Future<void> showBackupPanel(
  BuildContext context,
  BackupRepository repository,
) => showModalBottomSheet<void>(
  context: context,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _BackupPanel(repository),
);

class _BackupPanel extends StatefulWidget {
  const _BackupPanel(this.repository);
  final BackupRepository repository;

  @override
  State<_BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends State<_BackupPanel> {
  static const _files = MethodChannel('money_tracker/documents');
  bool _busy = false;
  String? _message;

  Future<File> _recovery() async => File(
    '${(await getApplicationSupportDirectory()).path}/before-restore.json',
  );

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final message = await action();
      if (mounted) setState(() => _message = message);
    } on FormatException {
      if (mounted)
        setState(
          () => _message = 'This file is not a valid, supported backup.',
        );
    } catch (_) {
      if (mounted)
        setState(
          () =>
              _message = 'Could not complete the operation. Please try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _save(
    String content,
    String extension, {
    String prefix = 'money-tracker',
  }) async {
    final stamp = DateTime.now().toUtc().toIso8601String().replaceAll(':', '-');
    final saved = await _files.invokeMethod<bool>('save', {
      'name': '$prefix-$stamp.$extension',
      'mime': extension == 'csv' ? 'text/csv' : 'application/json',
      'bytes': Uint8List.fromList(utf8.encode(content)),
    });
    return saved == true ? 'File saved.' : null;
  }

  Future<String?> _restore() async {
    final bytes = await _files.invokeMethod<Uint8List>('open');
    if (bytes == null || !mounted) return null;
    final content = utf8.decode(bytes);
    final count = await widget.repository.inspect(content);
    if (!mounted) return null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace current data?'),
        content: Text(
          'This backup has $count active transactions. Restoring it replaces '
          'your current data. A recovery copy is saved on this device first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return null;
    await widget.repository.restore(content, await _recovery());
    return 'Backup restored.';
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Close',
                onPressed: _busy ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ),
            Text(
              'Export and import',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Backup and CSV files contain readable financial data. Choose where to save them.',
              ),
            ),
            ListTile(
              title: const Text('Export backup'),
              enabled: !_busy,
              onTap: () => _run(
                () async =>
                    _save(await widget.repository.exportBackup(), 'json'),
              ),
            ),
            ListTile(
              title: const Text('Restore backup'),
              enabled: !_busy,
              onTap: () => _run(_restore),
            ),
            ListTile(
              title: const Text('Export transactions as CSV'),
              enabled: !_busy,
              onTap: () => _run(
                () async => _save(await widget.repository.exportCsv(), 'csv'),
              ),
            ),
            ListTile(
              title: const Text('Export pre-restore recovery copy'),
              enabled: !_busy,
              onTap: () => _run(() async {
                final copy = await _recovery();
                if (!await copy.exists())
                  return 'No recovery copy has been saved yet.';
                return _save(
                  await copy.readAsString(),
                  'json',
                  prefix: 'before-restore',
                );
              }),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Semantics(liveRegion: true, child: Text(_message!)),
              ),
          ],
        ),
      ),
    ),
  );
}
