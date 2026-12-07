import 'package:material_ui/material_ui.dart';

import 'package:url_launcher/url_launcher.dart';

import 'journal_icon.dart';

/// One credited piece of art, font or other asset.
class Credit {
  const Credit(this.subject, this.author, this.license,
      {this.note, this.licenseUrl});

  /// What the credit is for, e.g. "Intellivision photo".
  final String subject;
  final String author;
  final String license;
  final String? note;

  /// Link to the license text; the credit opens it when tapped.
  final String? licenseUrl;
}

const String _commonsEdited = 'via Wikimedia Commons, cropped and recolored';

/// Photos whose license requires attribution. The edited cutouts are shared
/// under the same license as their source photos.
const List<Credit> photoCredits = [
  Credit('Amiga 600 photo', 'Ajne01', 'CC BY-SA 4.0', note: _commonsEdited),
  Credit('Amstrad CPC 464 photo', 'Rama & Musée Bolo', 'CC BY-SA 2.0 FR',
      note: _commonsEdited),
  Credit('Apple II photo', 'Rama & Musée Bolo', 'CC BY-SA 2.0 FR',
      note: _commonsEdited),
  Credit('Arcadia 2001 photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Atari 7800 photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Atari 1040STf photo', 'Bill Bertram', 'CC BY 2.5',
      note: 'via Wikimedia Commons, cropped, modified (screen blanked)',
      licenseUrl: 'https://creativecommons.org/licenses/by/2.5/'),
  Credit('Atari 800XL photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Bally Astrocade photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Dragon 32 photo', 'Liftarn, edited by Bill Bertram', 'CC BY-SA 2.0',
      note: _commonsEdited),
  Credit('Fairchild Channel F photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('IBM PC 5150 photo (DOS)', 'Ruben de Rijcke', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Intellivision photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('Magnavox Odyssey 2 photo', 'Evan-Amos', 'CC BY-SA 3.0',
      note: _commonsEdited),
  Credit('TI-99/4A photo', 'Rama & Musée Bolo', 'CC BY-SA 2.0 FR',
      note: _commonsEdited),
  Credit('TRS-80 Color Computer photo', 'Bilby', 'CC BY 3.0',
      note: _commonsEdited),
  Credit('Vectrex photo', 'Evan-Amos', 'CC BY-SA 3.0', note: _commonsEdited),
  Credit('ZX Spectrum photo', 'Bill Bertram', 'CC BY-SA 2.5',
      note: _commonsEdited),
];

/// Public-domain photos: no credit is required, but it's given with thanks.
const List<Credit> publicDomainCredits = [
  Credit(
    'Atari 2600, Atari 5200, ColecoVision, Commodore 64, VIC-20, NES, '
        'Master System, SG-1000, Game Boy, TurboGrafx-16 and Atari Lynx photos',
    'Evan-Amos',
    'Public domain',
    note: 'via Wikimedia Commons',
  ),
  Credit('BBC Micro photo', 'Stuart Brady, restored by Ubcule', 'Public domain',
      note: 'via Wikimedia Commons'),
  Credit('Sony HitBit HB-10P photo (MSX)', 'Doppelgangland, edited by Ubcule',
      'Public domain', note: 'via Wikimedia Commons'),
  Credit('NEC PC-8001mkII photo', 'MAME Development', 'CC0 1.0',
      note: 'via Wikimedia Commons'),
];

const List<Credit> fontCredits = [
  Credit('Righteous font', 'Astigmatic (Brian J. Bonislawsky)',
      'SIL Open Font License 1.1'),
  Credit('EightBit Atari font', 'Steve Boswell', 'SIL Open Font License 1.1'),
  Credit(
    'Room name plate fonts: Press Start 2P, Bungee, Monoton, Audiowide, '
        'Orbitron, Shrikhand, Pacifico, Black Ops One, Silkscreen, Russo One',
    'Their authors, via Google Fonts',
    'SIL Open Font License 1.1',
  ),
];

const String trademarkNotice =
    'Attract Mode is an independent app. It is not affiliated with, endorsed '
    'by or sponsored by any of the companies whose systems appear in it. All '
    'product names, logos and brands are the property of their respective '
    'owners and are used only to identify the systems your scores belong to.';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(text, style: theme.textTheme.titleMedium),
        );

    Widget tile(Credit c) => ListTile(
          dense: true,
          title: Text(c.subject),
          subtitle: Text(
            [c.author, c.license, if (c.note != null) c.note!].join(' · '),
          ),
          trailing: c.licenseUrl == null
              ? null
              : const Icon(Icons.open_in_new, size: 18),
          onTap: c.licenseUrl == null
              ? null
              : () => launchUrl(Uri.parse(c.licenseUrl!),
                  mode: LaunchMode.externalApplication),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Credits')),
      body: ListView(
        padding: EdgeInsets.only(bottom: backToJournalPadding(context)),
        children: [
          header('System photos'),
          for (final c in photoCredits) tile(c),
          header('Public-domain photos'),
          for (final c in publicDomainCredits) tile(c),
          header('Fonts'),
          for (final c in fontCredits) tile(c),
          header('Other art'),
          const ListTile(
            dense: true,
            title: Text('Arcade card art'),
            subtitle: Text('Generated with Google Gemini'),
          ),
          const ListTile(
            dense: true,
            title: Text('Woodgrain texture, app icon and logo'),
            subtitle: Text('Original art made for Attract Mode'),
          ),
          header('Trademarks'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(trademarkNotice),
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('Open-source licenses'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Attract Mode',
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: backToJournalRow(),
    );
  }
}
