import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import '../models.dart';
import '../store.dart';
import 'widgets.dart';

class AddGameSheet extends StatefulWidget {
  const AddGameSheet({super.key, required this.store});

  final AppStore store;

  @override
  State<AddGameSheet> createState() => _AddGameSheetState();
}

class _AddGameSheetState extends State<AddGameSheet> {
  final _nameController = TextEditingController();
  List<RetroSystem> _systems = [];
  RetroSystem? _system;
  String? _boxArtPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    widget.store.repo.getSystems().then((systems) {
      if (mounted) {
        setState(() {
          _systems = systems;
          _system = systems.isNotEmpty ? systems.first : null;
        });
      }
    });
  }

  void _premiumSnack() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This feature requires a premium subscription.')),
    );
  }

  Future<void> _fetchBoxArt() async {
    final name = _nameController.text.trim();
    final system = _system;
    if (name.isEmpty || system == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a game name first.')),
      );
      return;
    }
    if (!widget.store.isPremium) {
      _premiumSnack();
      return;
    }
    if (!widget.store.screenscraper.isConfigured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ScreenScraper credentials are not configured.')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final path = await widget.store.screenscraper.fetchAndCacheBoxArt(
        systemId: system.screenscraperId,
        query: name,
      );
      if (mounted) {
        setState(() => _boxArtPath = path);
        if (path == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No box art found for that name.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Box art fetch failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 90);
    if (x == null) return;
    final path = await widget.store.storage.savePickedImage(x, subdir: 'boxart');
    if (mounted) setState(() => _boxArtPath = path);
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final system = _system;
    if (name.isEmpty || system == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a game name and pick a system.')),
      );
      return;
    }
    setState(() => _busy = true);
    await widget.store.repo.addGame(
      systemId: system.id,
      name: name,
      boxArtPath: _boxArtPath,
    );
    if (mounted) Navigator.of(context).pop();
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
            Text('Add game', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Game name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<RetroSystem>(
              initialValue: _system,
              decoration: const InputDecoration(
                labelText: 'System',
                border: OutlineInputBorder(),
              ),
              items: _systems
                  .map(
                    (s) => DropdownMenuItem(value: s, child: Text(s.name)),
                  )
                  .toList(),
              onChanged: (s) => setState(() => _system = s),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                boxArtImage(
                  _boxArtPath,
                  width: 72,
                  height: 100,
                  accent: _system?.accentColors,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _busy ? null : _fetchBoxArt,
                        icon: const Icon(Icons.cloud_download),
                        label: const Text('Fetch box art'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('From photos'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _pickImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Take photo'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save game'),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
