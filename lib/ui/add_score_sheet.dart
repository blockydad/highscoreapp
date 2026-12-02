import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/media_paths.dart';
import '../store.dart';

class AddScoreSheet extends StatefulWidget {
  const AddScoreSheet({super.key, required this.store, required this.game});

  final AppStore store;
  final Game game;

  @override
  State<AddScoreSheet> createState() => _AddScoreSheetState();
}

class _AddScoreSheetState extends State<AddScoreSheet> {
  static const int _newValue = -1;

  final _scoreController = TextEditingController();
  final _newModeController = TextEditingController();
  final _newDifficultyController = TextEditingController();

  List<GameMode> _modes = [];
  List<GameDifficulty> _difficulties = [];
  int? _modeId;
  int? _difficultyId;
  bool _creatingMode = false;
  bool _creatingDifficulty = false;
  DateTime _date = DateTime.now();
  String? _screenshotPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final modes = await widget.store.repo.getModes(widget.game.id);
    final difficulties = await widget.store.repo.getDifficulties(widget.game.id);
    if (mounted) {
      setState(() {
        _modes = modes;
        _difficulties = difficulties;
      });
    }
  }

  void _premiumSnack() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Attaching screenshots requires a premium subscription.')),
    );
  }

  Future<void> _pickScreenshot(ImageSource source) async {
    if (!widget.store.isPremium) {
      _premiumSnack();
      return;
    }
    final x = await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (x == null) return;
    final path = await widget.store.storage.savePickedImage(x, subdir: 'screenshots');
    if (mounted) setState(() => _screenshotPath = path);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final score = int.tryParse(_scoreController.text.trim().replaceAll(',', ''));
    if (score == null || score < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid score.')),
      );
      return;
    }
    setState(() => _busy = true);
    int? modeId = _modeId;
    if (_creatingMode) {
      final label = _newModeController.text.trim();
      modeId = label.isEmpty
          ? null
          : await widget.store.repo.getOrCreateMode(widget.game.id, label);
    }
    int? difficultyId = _difficultyId;
    if (_creatingDifficulty) {
      final label = _newDifficultyController.text.trim();
      difficultyId = label.isEmpty
          ? null
          : await widget.store.repo.getOrCreateDifficulty(widget.game.id, label);
    }
    await widget.store.repo.addScore(
      gameId: widget.game.id,
      score: score,
      modeId: modeId,
      difficultyId: difficultyId,
      achievedOn: DateFormat('yyyy-MM-dd').format(_date),
      screenshotPath: _screenshotPath,
    );
    if (mounted) Navigator.of(context).pop();
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      );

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
            Text('Add high score', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              controller: _scoreController,
              decoration: _decoration('Score *'),
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _creatingMode ? _newValue : _modeId,
              decoration: _decoration('Game mode'),
              items: [
                const DropdownMenuItem<int>(
                  value: null,
                  child: Text('— none —'),
                ),
                ..._modes.map(
                  (m) => DropdownMenuItem<int>(value: m.id, child: Text(m.label)),
                ),
                const DropdownMenuItem<int>(
                  value: _newValue,
                  child: Text('New mode…'),
                ),
              ],
              onChanged: (v) => setState(() {
                _creatingMode = v == _newValue;
                _modeId = v == _newValue ? null : v;
              }),
            ),
            if (_creatingMode) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _newModeController,
                decoration: _decoration('New mode name'),
              ),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _creatingDifficulty ? _newValue : _difficultyId,
              decoration: _decoration('Difficulty level'),
              items: [
                const DropdownMenuItem<int>(
                  value: null,
                  child: Text('— none —'),
                ),
                ..._difficulties.map(
                  (d) => DropdownMenuItem<int>(value: d.id, child: Text(d.label)),
                ),
                const DropdownMenuItem<int>(
                  value: _newValue,
                  child: Text('New difficulty…'),
                ),
              ],
              onChanged: (v) => setState(() {
                _creatingDifficulty = v == _newValue;
                _difficultyId = v == _newValue ? null : v;
              }),
            ),
            if (_creatingDifficulty) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _newDifficultyController,
                decoration: _decoration('New difficulty name'),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(DateFormat.yMMMd().format(_date)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (MediaPaths.existingFile(_screenshotPath) case final shot?) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      shot,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickScreenshot(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Screenshot'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickScreenshot(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('From photos'),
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
                    : const Text('Save score'),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
