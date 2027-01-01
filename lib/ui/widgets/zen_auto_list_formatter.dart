import 'package:flutter/services.dart';

/// WhatsApp / Notion-style automatic list continuation for multiline note fields.
///
/// Behavior when the user presses Enter:
/// - `1. First item` + Enter -> inserts `2. ` on the next line
/// - `1) First item` + Enter -> inserts `2) ` on the next line
/// - `- Item` / `• Item` / `* Item` + Enter -> repeats the same bullet
/// - `[ ] Task` + Enter -> inserts `[ ] `
/// - Pressing Enter on an empty list marker (e.g. bare `2. ` or `- `) clears
///   the marker and exits the list cleanly.
class ZenAutoListTextInputFormatter extends TextInputFormatter {
  const ZenAutoListTextInputFormatter();

  static final RegExp _numberedLine =
      RegExp(r'^([ \t]*)(\d+)([.)])([ \t]+)(.*)$');
  static final RegExp _emptyNumberedLine = RegExp(r'^([ \t]*)(\d+)[.)][ \t]*$');

  static final RegExp _bulletLine = RegExp(r'^([ \t]*)([-•*])([ \t]+)(.*)$');
  static final RegExp _emptyBulletLine = RegExp(r'^([ \t]*)([-•*])[ \t]*$');

  static final RegExp _checkboxLine =
      RegExp(r'^([ \t]*)\[[ xX]\]([ \t]+)(.*)$');
  static final RegExp _emptyCheckboxLine =
      RegExp(r'^([ \t]*)\[[ xX]\][ \t]*$');

  static int _countNewlines(String s) {
    int count = 0;
    for (int i = 0; i < s.length; i++) {
      if (s.codeUnitAt(i) == 10) count++;
    }
    return count;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final sel = newValue.selection;
    if (!sel.isCollapsed || sel.baseOffset <= 0) return newValue;

    final cursor = sel.baseOffset;
    if (cursor > newValue.text.length || newValue.text[cursor - 1] != '\n') {
      return newValue;
    }

    // Trigger only when a single Enter/newline was inserted (avoids multi-line paste
    // and deletions). Works reliably even when Android IME autocorrects on Enter.
    if (_countNewlines(newValue.text) != _countNewlines(oldValue.text) + 1) {
      return newValue;
    }

    final newlinePos = cursor - 1;
    final prevNewlinePos =
        newlinePos > 0 ? newValue.text.lastIndexOf('\n', newlinePos - 1) : -1;
    final lineStart = prevNewlinePos + 1;
    final prevLine = newValue.text.substring(lineStart, newlinePos);

    // 1. Exit list cleanly when pressing Enter on an empty list marker
    if (_emptyNumberedLine.hasMatch(prevLine) ||
        _emptyBulletLine.hasMatch(prevLine) ||
        _emptyCheckboxLine.hasMatch(prevLine)) {
      final before = newValue.text.substring(0, lineStart);
      final after = newValue.text.substring(cursor);
      return TextEditingValue(
        text: '$before$after',
        selection: TextSelection.collapsed(offset: before.length),
        composing: TextRange.empty,
      );
    }

    String? nextPrefix;

    // 2. Numbered list continuation (`1. ` -> `2. `, `1) ` -> `2) `)
    final numMatch = _numberedLine.firstMatch(prevLine);
    if (numMatch != null) {
      final indent = numMatch.group(1) ?? '';
      final number = int.tryParse(numMatch.group(2) ?? '');
      final punct = numMatch.group(3) ?? '.';
      final content = (numMatch.group(5) ?? '').trim();
      if (number != null) {
        if (content.isEmpty) {
          final before = newValue.text.substring(0, lineStart);
          final after = newValue.text.substring(cursor);
          return TextEditingValue(
            text: '$before$after',
            selection: TextSelection.collapsed(offset: before.length),
            composing: TextRange.empty,
          );
        }
        nextPrefix = '$indent${number + 1}$punct ';
      }
    }

    // 3. Checkbox list continuation (`[ ] task` -> `[ ] `)
    if (nextPrefix == null) {
      final cbMatch = _checkboxLine.firstMatch(prevLine);
      if (cbMatch != null) {
        final indent = cbMatch.group(1) ?? '';
        final content = (cbMatch.group(3) ?? '').trim();
        if (content.isEmpty) {
          final before = newValue.text.substring(0, lineStart);
          final after = newValue.text.substring(cursor);
          return TextEditingValue(
            text: '$before$after',
            selection: TextSelection.collapsed(offset: before.length),
            composing: TextRange.empty,
          );
        }
        nextPrefix = '$indent[ ] ';
      }
    }

    // 4. Bullet list continuation (`- `, `• `, `* `)
    if (nextPrefix == null) {
      final bulletMatch = _bulletLine.firstMatch(prevLine);
      if (bulletMatch != null) {
        final indent = bulletMatch.group(1) ?? '';
        final bullet = bulletMatch.group(2) ?? '-';
        final content = (bulletMatch.group(4) ?? '').trim();
        if (content.isEmpty) {
          final before = newValue.text.substring(0, lineStart);
          final after = newValue.text.substring(cursor);
          return TextEditingValue(
            text: '$before$after',
            selection: TextSelection.collapsed(offset: before.length),
            composing: TextRange.empty,
          );
        }
        nextPrefix = '$indent$bullet ';
      }
    }

    if (nextPrefix == null) return newValue;

    final before = newValue.text.substring(0, cursor);
    final after = newValue.text.substring(cursor);
    return TextEditingValue(
      text: '$before$nextPrefix$after',
      selection: TextSelection.collapsed(offset: cursor + nextPrefix.length),
      composing: TextRange.empty,
    );
  }
}
