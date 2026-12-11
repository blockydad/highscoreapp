import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/media_paths.dart';
import '../store.dart';
import 'widgets.dart';
import 'premium.dart';

class AddScoreSheet extends StatefulWidget {
  const AddScoreSheet({
    super.key,
    required this.store,
    required this.game,
    this.score,
  });

  final AppStore store;
  final Game game;

  /// When set, the sheet edits this score instead of adding one.
  final ScoreEntry? score;

  @override
  State<AddScoreSheet> createState() => _AddScoreSheetState();
}

class _AddScoreSheetState extends State<AddScoreSheet> {
  late final _scoreController = TextEditingController(
    text: widget.score?.score.toString(),
  );
  late final _modeController = TextEditingController(
    text: widget.score?.modeLabel,
  );
  late final _difficultyController = TextEditingController(
    text: widget.score?.difficultyLabel,
  );

  late final _controllerController = TextEditingController(
    text: widget.score?.controller,
  );
  late PlayedOn? _playedOn = PlayedOn.fromKey(widget.score?.playedOn);

  late DateTime _date = (widget.score == null
          ? null
          : DateTime.tryParse(widget.score!.achievedOn)) ??
      DateTime.now();
  late String? _screenshotPath = widget.score?.screenshotPath;
  bool _busy = false;

  @override
  void dispose() {
    _scoreController.dispose();
    _modeController.dispose();
    _difficultyController.dispose();
    _controllerController.dispose();
    super.dispose();
  }

  Future<void> _pickScreenshot(ImageSource source) async {
    if (!await requirePremium(
      context,
      widget.store,
      PremiumFeature.screenshots,
    )) {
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
    final modeLabel = _modeController.text.trim();
    final modeId = modeLabel.isEmpty
        ? null
        : await widget.store.repo.getOrCreateMode(widget.game.id, modeLabel);
    final difficultyLabel = _difficultyController.text.trim();
    final difficultyId = difficultyLabel.isEmpty
        ? null
        : await widget.store.repo
            .getOrCreateDifficulty(widget.game.id, difficultyLabel);
    final controller = _controllerController.text.trim();
    final achievedOn = DateFormat('yyyy-MM-dd').format(_date);
    final editing = widget.score;
    if (editing == null) {
      await widget.store.repo.addScore(
        gameId: widget.game.id,
        score: score,
        modeId: modeId,
        difficultyId: difficultyId,
        playedOn: _playedOn?.key,
        controller: controller.isEmpty ? null : controller,
        achievedOn: achievedOn,
        screenshotPath: _screenshotPath,
      );
    } else {
      await widget.store.repo.updateScore(
        id: editing.id,
        score: score,
        modeId: modeId,
        difficultyId: difficultyId,
        playedOn: _playedOn?.key,
        controller: controller.isEmpty ? null : controller,
        achievedOn: achievedOn,
        screenshotPath: _screenshotPath,
      );
    }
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
            Text(
              widget.score == null ? 'Add high score' : 'Edit high score',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(widget.game.name, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 12),
            TextField(
              controller: _scoreController,
              decoration: _decoration('Score *'),
              keyboardType: TextInputType.number,
              autofocus: widget.score == null,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _modeController,
              decoration: _decoration('Game mode (optional)'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _difficultyController,
              decoration: _decoration('Difficulty level (optional)'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<PlayedOn?>(
              key: const ValueKey('where-field'),
              initialValue: _playedOn,
              decoration: _decoration('Where (optional)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Not set')),
                for (final p in PlayedOn.values)
                  DropdownMenuItem(value: p, child: Text(p.label)),
              ],
              onChanged: (v) => setState(() => _playedOn = v),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('controller-field'),
              controller: _controllerController,
              decoration: _decoration('Controller (optional)'),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
            ),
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
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          shot,
                          width: 56,
                          height: 56,
                          cacheWidth: decodePx(context, 56),
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: -10,
                        right: -10,
                        child: IconButton(
                          tooltip: 'Remove screenshot',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black87,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(26, 26),
                            padding: EdgeInsets.zero,
                          ),
                          iconSize: 16,
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => _screenshotPath = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickScreenshot(ImageSource.camera),
                    icon: Icon(
                      widget.store.isPremium ? Icons.camera_alt : Icons.lock,
                    ),
                    label: const Text('Screenshot'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickScreenshot(ImageSource.gallery),
                    icon: Icon(
                      widget.store.isPremium ? Icons.photo_library : Icons.lock,
                    ),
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
                    : Text(
                        widget.score == null ? 'Save score' : 'Save changes',
                      ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}
