import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../ledger/data/database.dart';
import 'live_server.dart';

Future<void> showLivePcPanel(
  BuildContext context,
  AppDatabase db, {
  required LivePcServer? current,
  required ValueChanged<LivePcServer?> onChanged,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _LivePcPanel(db, current, onChanged),
);

class _LivePcPanel extends StatefulWidget {
  const _LivePcPanel(this.db, this.current, this.onChanged);
  final AppDatabase db;
  final LivePcServer? current;
  final ValueChanged<LivePcServer?> onChanged;
  @override
  State<_LivePcPanel> createState() => _LivePcPanelState();
}

class _LivePcPanelState extends State<_LivePcPanel> {
  static const _documents = MethodChannel('money_tracker/documents');
  late Future<List<InternetAddress>> _addresses = LivePcServer.addresses();
  InternetAddress? _address;
  late LivePcServer? _server = widget.current;
  bool _busy = false;
  String? _status;

  Future<File> _credential() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/pc-view-identity.pem');
  }

  Future<void> _start(InternetAddress address, {bool replace = false}) async {
    setState(() {
      _busy = true;
      _status = null;
    });
    LivePcServer? started;
    try {
      final file = await _credential();
      final enroll = replace || !await file.exists();
      final bytes = enroll
          ? await _documents.invokeMethod<Uint8List>('open')
          : await file.readAsBytes();
      if (!mounted || bytes == null) return;
      if (bytes.length > 128 * 1024) throw const FormatException();
      started = await LivePcServer.start(address, bytes, widget.db);
      if (!mounted) return;
      if (enroll) {
        final pending = File('${file.path}.tmp');
        await pending.writeAsBytes(bytes, flush: true);
        await pending.rename(file.path);
      }
      if (!mounted) return;
      final server = started;
      widget.onChanged(server);
      setState(() => _server = server);
      started = null;
    } catch (_) {
      if (mounted)
        setState(
          () => _status =
              'Could not start. Check the Wi-Fi address and TLS identity file.',
        );
    } finally {
      await started?.close();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Live PC view', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (_server case final server?) ...[
            const Text(
              'Open the private link in your PC browser. You can close this panel and keep tracking.',
            ),
            const SizedBox(height: 8),
            SelectableText(server.url.toString()),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: server.url.toString()),
                );
                if (mounted) setState(() => _status = 'Link copied');
              },
              child: const Text('Copy link'),
            ),
            OutlinedButton(
              onPressed: () async {
                widget.onChanged(null);
                await server.close();
                if (mounted) setState(() => _server = null);
              },
              child: const Text('Stop sharing'),
            ),
          ] else ...[
            const Text(
              'Choose your phone’s Wi-Fi address. The first connection needs a TLS identity file trusted by your PC.',
            ),
            FutureBuilder<List<InternetAddress>>(
              future: _addresses,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return const LinearProgressIndicator();
                final addresses = snapshot.data ?? [];
                if (addresses.isEmpty) {
                  return TextButton(
                    onPressed: () =>
                        setState(() => _addresses = LivePcServer.addresses()),
                    child: const Text('No private address found. Retry'),
                  );
                }
                final selected = _address ?? addresses.first;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButton<InternetAddress>(
                      value: selected,
                      onChanged: _busy
                          ? null
                          : (value) => setState(() => _address = value),
                      items: [
                        for (final address in addresses)
                          DropdownMenuItem(
                            value: address,
                            child: Text(address.address),
                          ),
                      ],
                    ),
                    FilledButton(
                      onPressed: _busy ? null : () => _start(selected),
                      child: const Text('Start sharing'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _start(selected, replace: true),
                      child: const Text('Use a different TLS identity'),
                    ),
                  ],
                );
              },
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_status != null) Text(_status!),
        ],
      ),
    ),
  );
}
