import 'package:material_ui/material_ui.dart';

import '../services/system_request_service.dart';
import '../store.dart';
import 'premium.dart';

/// Premium: ask for a system that isn't in the list yet.
Future<void> openRequestSystem(BuildContext context, AppStore store) async {
  if (!await requirePremium(context, store, PremiumFeature.requestSystem)) {
    return;
  }
  if (!context.mounted) return;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => RequestSystemSheet(store: store),
  );
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Request sent. Thanks!')));
  }
}

class RequestSystemSheet extends StatefulWidget {
  const RequestSystemSheet({super.key, required this.store});

  final AppStore store;

  @override
  State<RequestSystemSheet> createState() => _RequestSystemSheetState();
}

class _RequestSystemSheetState extends State<RequestSystemSheet> {
  final _name = TextEditingController();
  final _details = TextEditingController();
  bool _busy = false;

  /// Shown inside the sheet: a snackbar would sit hidden behind it.
  String? _nameError;
  String? _sendError;

  @override
  void dispose() {
    _name.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter the system you want added.');
      return;
    }
    setState(() {
      _busy = true;
      _nameError = null;
      _sendError = null;
    });
    final details = _details.text.trim();
    final sent = await widget.store.systemRequests.send(
      SystemRequest(
        name: name,
        details: details.isEmpty ? null : details,
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    if (sent) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _sendError =
            "Couldn't send your request. Check your connection and try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Request a new system',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const PremiumTag(small: true),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                "Missing a system you play? Tell us which one and we'll look "
                'at adding it, with its own card and colors.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _name,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) {
                  if (_nameError != null) setState(() => _nameError = null);
                },
                decoration: InputDecoration(
                  labelText: 'System *',
                  hintText: 'e.g. Sega Genesis, Neo Geo Pocket',
                  errorText: _nameError,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _details,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Anything else? (optional)',
                  hintText: 'Maker, years, region, games you want to log',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_sendError != null) ...[
                const SizedBox(height: 12),
                Row(
                  key: const Key('request-send-error'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.wifi_off,
                      size: 20,
                      color: Theme.of(context).colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _sendError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'Sending…' : 'Send request'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
