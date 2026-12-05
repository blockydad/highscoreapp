import 'dart:typed_data';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../services/media_paths.dart';
import '../store.dart';
import 'premium.dart';
import 'system_carousel.dart';
import 'widgets.dart';

/// Premium: put your own logo on a system's card (or take it off again).
Future<void> editCardLogo(
  BuildContext context,
  AppStore store,
  RetroSystem system,
) async {
  if (!await requirePremium(context, store, PremiumFeature.customLogo)) return;
  if (!context.mounted) return;
  final current = (await store.repo.getSystem(system.id))?.customLogoPath;
  if (!context.mounted) return;
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              'Card logo',
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: CardTitlePreview(
              system: system,
              logo: MediaPaths.existingFile(current),
            ),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.photo_library),
            title: Text(current == null ? 'Choose a logo image' : 'Change logo'),
            subtitle: const Text('A wide PNG with a transparent background looks best.'),
            onTap: () => Navigator.of(ctx).pop('pick'),
          ),
          if (current != null)
            ListTile(
              leading: const Icon(Icons.text_fields),
              title: const Text('Remove logo'),
              subtitle: const Text('Show the system name instead.'),
              onTap: () => Navigator.of(ctx).pop('remove'),
            ),
        ],
      ),
    ),
  );
  if (action == 'remove') {
    await store.repo.setSystemLogo(system.id, null);
    await store.reload();
    return;
  }
  if (action != 'pick') return;
  // PNG is kept as picked (no re-encoding), so transparency survives.
  final x = await ImagePicker().pickImage(source: ImageSource.gallery);
  if (x == null || !context.mounted) return;
  final bytes = await x.readAsBytes();
  final ext = x.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
  if (!context.mounted) return;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Use this logo?'),
      content: CardTitlePreview(system: system, logoBytes: bytes),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Use logo'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  final rel = await store.storage.saveImageBytes(
    bytes,
    subdir: 'logos',
    filename: '${DateTime.now().millisecondsSinceEpoch}-${system.id}.$ext',
  );
  await store.repo.setSystemLogo(system.id, rel);
  await store.reload();
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Logo set for ${system.name}.')),
    );
  }
}

/// The top of a system card (accent strip and title bar), as it will look
/// with [logo] / [logoBytes], or with the name when neither is given.
class CardTitlePreview extends StatelessWidget {
  const CardTitlePreview({
    super.key,
    required this.system,
    this.logo,
    this.logoBytes,
  });

  final RetroSystem system;
  final File? logo;
  final List<int>? logoBytes;

  @override
  Widget build(BuildContext context) {
    Widget title = SystemCardTitle(system.name);
    if (logoBytes != null) {
      title = Image.memory(
        Uint8List.fromList(logoBytes!),
        fit: BoxFit.contain,
        semanticLabel: system.name,
      );
    } else if (logo != null) {
      title = Image.file(logo!, fit: BoxFit.contain);
    }
    return Container(
      width: 260,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cream, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          accentBar(system.accentColors, height: 8),
          Container(
            color: const Color(0xFF1A1A1A),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
            child: SizedBox(height: SystemCardTitle.height, child: title),
          ),
        ],
      ),
    );
  }
}
