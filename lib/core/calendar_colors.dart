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
}

/// Curated 24-color Zen chat palette (ordered Berry -> Birch),
/// keeping legacy IDs '1'..'11' backwards-compatible with existing chats
/// and mapping all 24 swatches safely to Google Calendar API event colorIds.
class GoogleCalendarColors {
  static const List<GoogleCalendarColor> presets = [
    GoogleCalendarColor(
      id: '12',
      name: 'Berry',
      color: Color(0xFFC94A74),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '13',
      name: 'Rose',
      color: Color(0xFFEF527C),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '4',
      name: 'Flamingo',
      color: Color(0xFFF99289),
      googleEventColorId: '4',
    ),
    GoogleCalendarColor(
      id: '11',
      name: 'Tomato',
      color: Color(0xFFF24A2A),
      googleEventColorId: '11',
    ),
    GoogleCalendarColor(
      id: '6',
      name: 'Tangerine',
      color: Color(0xFFFA7242),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '14',
      name: 'Pumpkin',
      color: Color(0xFFFB8534),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '15',
      name: 'Marigold',
      color: Color(0xFFFBA536),
      googleEventColorId: '6',
    ),
    GoogleCalendarColor(
      id: '16',
      name: 'Mango',
      color: Color(0xFFFBCB49),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '5',
      name: 'Banana',
      color: Color(0xFFEFCF5C),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '17',
      name: 'Citron',
      color: Color(0xFFCED453),
      googleEventColorId: '5',
    ),
    GoogleCalendarColor(
      id: '18',
      name: 'Pistachio',
      color: Color(0xFF8CC25E),
      googleEventColorId: '2',
    ),
    GoogleCalendarColor(
      id: '10',
      name: 'Basil',
      color: Color(0xFF2D9861),
      googleEventColorId: '10',
    ),
    GoogleCalendarColor(
      id: '2',
      name: 'Sage',
      color: Color(0xFF42C58F),
      googleEventColorId: '2',
    ),
    GoogleCalendarColor(
      id: '19',
      name: 'Peacock',
      color: Color(0xFF25AC9A),
      googleEventColorId: '7',
    ),
    GoogleCalendarColor(
      id: '7',
      name: 'Sky',
      color: Color(0xFF64ADE6),
      googleEventColorId: '7',
    ),
    GoogleCalendarColor(
      id: '20',
      name: 'Cobalt',
      color: Color(0xFF789AF0),
      googleEventColorId: '9',
    ),
    GoogleCalendarColor(
      id: '1',
      name: 'Lavender',
      color: Color(0xFF929ACE),
      googleEventColorId: '1',
    ),
    GoogleCalendarColor(
      id: '9',
      name: 'Blueberry',
      color: Color(0xFF6B6EB5),
      googleEventColorId: '9',
    ),
    GoogleCalendarColor(
      id: '21',
      name: 'Wisteria',
      color: Color(0xFFBDAFDB),
      googleEventColorId: '1',
    ),
    GoogleCalendarColor(
      id: '22',
      name: 'Amethyst',
      color: Color(0xFFAA85B4),
      googleEventColorId: '3',
    ),
    GoogleCalendarColor(
      id: '3',
      name: 'Grape',
      color: Color(0xFF9D59AF),
      googleEventColorId: '3',
    ),
    GoogleCalendarColor(
      id: '23',
      name: 'Cocoa',
      color: Color(0xFF8F7166),
      googleEventColorId: '8',
    ),
    GoogleCalendarColor(
      id: '8',
      name: 'Graphite',
      color: Color(0xFF7B7B7B),
      googleEventColorId: '8',
    ),
    GoogleCalendarColor(
      id: '24',
      name: 'Birch',
      color: Color(0xFFB5AC9E),
      googleEventColorId: '8',
    ),
  ];

  static GoogleCalendarColor byId(String id) {
    return presets.firstWhere(
      (c) => c.id == id,
      orElse: () => presets[14], // Default Sky ('7')
    );
  }
}
