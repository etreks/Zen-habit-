import 'package:flutter/material.dart';

class GoogleCalendarColor {
  final String id; // '1' through '24'
  final String name;
  final Color color;

  /// Nearest official Google Calendar API v3 event colorId ('1'..'11')
  /// used when syncing blocks to Google Calendar.
  final String googleEventColorId;

  const GoogleCalendarColor({
    required this.id,
    required this.name,
    required this.color,
    required this.googleEventColorId,
  });

  Color get ink => GoogleCalendarColors.inkFor(color);
}

/// Curated Version 5 (Galerie Chroma) vivid pigment palette + legacy IDs '1'..'24'.
/// Keeps every existing chat's `calendarColorId` 100% backwards-compatible while
/// giving the 12 core pigments first-class prominence in the 6x2 Chat Editor picker.
class GoogleCalendarColors {
  static Color inkFor(Color bg) =>
      bg.computeLuminance() > 0.44 ? const Color(0xFF09090B) : Colors.white;

  /// Primary 12 curated Galerie Chroma pigments (displayed as a 6×2 grid).
  static const List<GoogleCalendarColor> v5Palette = [
    GoogleCalendarColor(
      id: '5',
      name: 'Cadmium',
      color: Color(0xFFFFD400),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '9',
      name: 'Ultramarine',
      color: Color(0xFF0047FF),
      googleEventColorId: '9',
    ),
    GoogleCalendarColor(
      id: '11',
      name: 'Vermilion',
      color: Color(0xFFFF3B1F),
      googleEventColorId: '11',
    ),
    GoogleCalendarColor(
      id: '3',
      name: 'Violet',
      color: Color(0xFF6D28FF),
      googleEventColorId: '3',
    ),
    GoogleCalendarColor(
      id: '10',
      name: 'Signal',
      color: Color(0xFF00C853),
      googleEventColorId: '10',
    ),
    GoogleCalendarColor(
      id: '13',
      name: 'Magenta',
      color: Color(0xFFFF1E8E),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '6',
      name: 'Tangerine',
      color: Color(0xFFFF5E0F),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '7',
      name: 'Sky Cobalt',
      color: Color(0xFF527CFF),
      googleEventColorId: '7',
    ),
    GoogleCalendarColor(
      id: '19',
      name: 'Cyan',
      color: Color(0xFF00B8D9),
      googleEventColorId: '7',
    ),
    GoogleCalendarColor(
      id: '17',
      name: 'Acid Lime',
      color: Color(0xFFA3E635),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '2',
      name: 'Forest',
      color: Color(0xFF0F5132),
      googleEventColorId: '2',
    ),
    GoogleCalendarColor(
      id: '8',
      name: 'Obsidian',
      color: Color(0xFF09090B),
      googleEventColorId: '8',
    ),
  ];

  /// Complete 24-color registry (v5 core 12 + legacy IDs for seamless upgrades).
  static const List<GoogleCalendarColor> presets = [
    ...v5Palette,
    GoogleCalendarColor(
      id: '12',
      name: 'Berry',
      color: Color(0xFFE11D48),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '4',
      name: 'Coral',
      color: Color(0xFFFF6B6B),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '14',
      name: 'Amber',
      color: Color(0xFFFF8A00),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '15',
      name: 'Marigold',
      color: Color(0xFFFFB703),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '16',
      name: 'Sun',
      color: Color(0xFFFFBC0E),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '18',
      name: 'Mint',
      color: Color(0xFF10B981),
      googleEventColorId: '2',
    ),
    GoogleCalendarColor(
      id: '20',
      name: 'Cobalt',
      color: Color(0xFF3B82F6),
      googleEventColorId: '9',
    ),
    GoogleCalendarColor(
      id: '1',
      name: 'Periwinkle',
      color: Color(0xFF6366F1),
      googleEventColorId: '1',
    ),
    GoogleCalendarColor(
      id: '21',
      name: 'Iris',
      color: Color(0xFF8B5CF6),
      googleEventColorId: '1',
    ),
    GoogleCalendarColor(
      id: '22',
      name: 'Plum',
      color: Color(0xFFA855F7),
      googleEventColorId: '3',
    ),
    GoogleCalendarColor(
      id: '23',
      name: 'Umber',
      color: Color(0xFF78350F),
      googleEventColorId: '8',
    ),
    GoogleCalendarColor(
      id: '24',
      name: 'Stone',
      color: Color(0xFF71717A),
      googleEventColorId: '8',
    ),
  ];

  static GoogleCalendarColor byId(String id) {
    return presets.firstWhere(
      (c) => c.id == id,
      orElse: () => v5Palette[1], // Default Ultramarine ('9')
    );
  }
}
