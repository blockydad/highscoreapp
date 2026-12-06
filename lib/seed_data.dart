/// Preset systems. `key` is a stable id that never changes, so renames and
/// new systems reach existing installs (see `syncSeedSystems` in db.dart).
/// `aliases` lists former names, used to match rows created before keys existed.
/// `mergedKeys` lists former systems folded into this one: their games move
/// here and the old rows are removed (see `syncSeedSystems`).
const List<Map<String, Object>> seedSystems = [
  {'key': 'atari-2600', 'name': 'Atari 2600', 'accentColors': ['#6B4226'], 'screenscraperId': '26', 'imageAsset': 'assets/system_images/atari-2600.png'},
  {'key': 'intellivision', 'name': 'Mattel Intellivision', 'accentColors': ['#F5F0DC'], 'screenscraperId': '115', 'imageAsset': 'assets/system_images/intellivision.png'},
  {'key': 'odyssey2', 'name': 'Magnavox Odyssey 2 / Philips Videopac', 'accentColors': ['#C0C0C0'], 'screenscraperId': '104', 'imageAsset': 'assets/system_images/odyssey2.png'},
  {'key': 'astrocade', 'name': 'Bally Astrocade', 'accentColors': ['#D42B2B'], 'screenscraperId': '44', 'imageAsset': 'assets/system_images/astrocade.png'},
  {'key': 'vectrex', 'name': 'Vectrex', 'accentColors': ['#00E5FF', '#40E0D0'], 'screenscraperId': '102', 'imageAsset': 'assets/system_images/vectrex.png'},
  {'key': 'colecovision', 'name': 'ColecoVision / Adam', 'accentColors': ['#FF004D', '#FFA300', '#FFEC27', '#00E436', '#29ADFF'], 'screenscraperId': '48', 'imageAsset': 'assets/system_images/colecovision.png'},
  {'key': 'channelf', 'name': 'Fairchild Channel F', 'accentColors': ['#D42B2B', '#FFFFFF'], 'screenscraperId': '80', 'imageAsset': 'assets/system_images/channelf.png'},
  {'key': 'arcadia-2001', 'name': 'Arcadia 2001', 'accentColors': ['#6B4226', '#808080'], 'screenscraperId': '94', 'imageAsset': 'assets/system_images/arcadia-2001.png'},
  {'key': 'atari-5200', 'name': 'Atari 5200', 'accentColors': ['#2B4BD4'], 'screenscraperId': '40', 'imageAsset': 'assets/system_images/atari-5200.png'},
  {'key': 'atari-7800', 'name': 'Atari 7800', 'accentColors': ['#FFD400'], 'screenscraperId': '41', 'imageAsset': 'assets/system_images/atari-7800.png'},
  {'key': 'nes', 'name': 'NES / Famicom', 'accentColors': ['#9E9E9E', '#7B1E2B'], 'screenscraperId': '3', 'imageAsset': 'assets/system_images/nes.png'},
  {'key': 'atari-8bit', 'name': 'Atari 8-bit Computers', 'accentColors': ['#E8DCC0'], 'screenscraperId': '43', 'imageAsset': 'assets/system_images/atari-8bit.png'},
  {'key': 'trs-80', 'name': 'TRS-80', 'accentColors': ['#D42B2B', '#00A651', '#2B4BD4'], 'screenscraperId': '144', 'imageAsset': 'assets/system_images/trs-80.png'},
  {'key': 'vic-20', 'name': 'Commodore VIC-20', 'accentColors': ['#C9A227'], 'screenscraperId': '73', 'imageAsset': 'assets/system_images/vic-20.png'},
  {'key': 'c64', 'name': 'Commodore 64', 'accentColors': ['#1F2A6B'], 'screenscraperId': '66', 'imageAsset': 'assets/system_images/c64.png'},
  {'key': 'apple-ii', 'name': 'Apple II', 'accentColors': ['#4CD964'], 'screenscraperId': '86', 'imageAsset': 'assets/system_images/apple-ii.png', 'aliases': ['Apple II Computers']},
  {'key': 'zx-spectrum', 'name': 'ZX Spectrum', 'accentColors': ['#D42B2B', '#FFD400', '#40E0D0'], 'screenscraperId': '76', 'imageAsset': 'assets/system_images/zx-spectrum.png'},
  {'key': 'nec-pc', 'name': 'NEC PC', 'accentColors': ['#E60012'], 'screenscraperId': '221', 'imageAsset': 'assets/system_images/nec-pc.png', 'aliases': ['NEC PC-8801', 'PC-88']},
  {'key': 'dos', 'name': 'DOS', 'accentColors': ['#C0C0C0'], 'screenscraperId': '135', 'imageAsset': 'assets/system_images/dos.png', 'aliases': ['IBM PC', 'MS-DOS'], 'mergedKeys': ['ibm-pc', 'ms-dos']},
  {'key': 'sg-1000', 'name': 'Sega SG-1000', 'accentColors': ['#2B4BD4', '#FFFFFF'], 'screenscraperId': '109', 'imageAsset': 'assets/system_images/sg-1000.png'},
  {'key': 'master-system', 'name': 'Sega Master System', 'accentColors': ['#13579E', '#DC143C'], 'screenscraperId': '2', 'imageAsset': 'assets/system_images/master-system.png'},
  {'key': 'ti-99-4a', 'name': 'TI-99/4A', 'accentColors': ['#C0C0C0'], 'screenscraperId': '205', 'imageAsset': 'assets/system_images/ti-99-4a.png'},
  {'key': 'bbc-micro', 'name': 'BBC Micro (Acorn)', 'accentColors': ['#00A651', '#FFFFFF'], 'screenscraperId': '37', 'imageAsset': 'assets/system_images/bbc-micro.png', 'aliases': ['Acorn Computers']},
  {'key': 'amstrad', 'name': 'Amstrad Computers', 'accentColors': ['#9C2249', '#00A651'], 'screenscraperId': '65', 'imageAsset': 'assets/system_images/amstrad.png'},
  {'key': 'dragon-32', 'name': 'Dragon 32', 'accentColors': ['#FFFFFF', '#FF004D', '#FFA300', '#FFEC27', '#00E436', '#29ADFF'], 'screenscraperId': '91', 'imageAsset': 'assets/system_images/dragon-32.png'},
  {'key': 'msx', 'name': 'MSX Computers', 'accentColors': ['#000000'], 'screenscraperId': '113', 'imageAsset': 'assets/system_images/msx.png'},
  {'key': 'amiga', 'name': 'Commodore Amiga', 'accentColors': ['#E8DCC0', '#808080'], 'screenscraperId': '64', 'imageAsset': 'assets/system_images/amiga.png'},
  {'key': 'game-boy', 'name': 'Game Boy', 'accentColors': ['#C8C4BE', '#9A2257', '#2E3192'], 'screenscraperId': '9', 'imageAsset': 'assets/system_images/game-boy.png'},
  {'key': 'turbografx-16', 'name': 'TurboGrafx-16 / PC Engine', 'accentColors': ['#1C1C1C', '#F26522', '#FFC20E'], 'screenscraperId': '31', 'imageAsset': 'assets/system_images/turbografx-16.png'},
  {'key': 'atari-lynx', 'name': 'Atari Lynx', 'accentColors': ['#FF0000', '#FFCC00'], 'screenscraperId': '28', 'imageAsset': 'assets/system_images/atari-lynx.png'},
  {'key': 'atari-st', 'name': 'Atari ST', 'accentColors': ['#4FA1D5', '#9B9B9B'], 'screenscraperId': '42', 'imageAsset': 'assets/system_images/atari-st.png'},
  {'key': 'arcade', 'name': 'Arcade', 'accentColors': ['#FF2E88', '#00F0FF', '#F5FF00'], 'screenscraperId': '75', 'imageAsset': 'assets/system_images/arcade.png'},
];
