import 'package:flutter/material.dart';

class GoogleCalendarColor {
  final String id; // '1' through '11'
  final String name;
  final Color color;

  const GoogleCalendarColor({
    required this.id,
    required this.name,
    required this.color,
  });
}

/// Official Google Calendar API v3 event colors (colorId 1..11) — exact hex
/// values rendered on Google Calendar event blocks.
class GoogleCalendarColors {
  static const List<GoogleCalendarColor> presets = [
    GoogleCalendarColor(id: '1', name: 'Lavender', color: Color(0xFF7986CB)),
    GoogleCalendarColor(id: '2', name: 'Sage', color: Color(0xFF33B679)),
    GoogleCalendarColor(id: '3', name: 'Grape', color: Color(0xFF8E24AA)),
    GoogleCalendarColor(id: '4', name: 'Flamingo', color: Color(0xFFE67C73)),
    GoogleCalendarColor(id: '5', name: 'Banana', color: Color(0xFFF6BF26)),
    GoogleCalendarColor(id: '6', name: 'Tangerine', color: Color(0xFFF4511E)),
    GoogleCalendarColor(id: '7', name: 'Peacock', color: Color(0xFF039BE5)),
    GoogleCalendarColor(id: '8', name: 'Graphite', color: Color(0xFF616161)),
    GoogleCalendarColor(id: '9', name: 'Blueberry', color: Color(0xFF3F51B5)),
    GoogleCalendarColor(id: '10', name: 'Basil', color: Color(0xFF0B8043)),
    GoogleCalendarColor(id: '11', name: 'Tomato', color: Color(0xFFD50000)),
  ];

  static GoogleCalendarColor byId(String id) {
    return presets.firstWhere(
      (c) => c.id == id,
      orElse: () => presets[6], // Default Peacock ('7')
    );
  }
}
