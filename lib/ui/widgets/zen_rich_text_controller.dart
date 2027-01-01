import 'package:flutter/material.dart';

/// Matches WhatsApp-style inline markdown tokens within a single line:
/// - `*bold*`
/// - `_italic_`
/// - `~strikethrough~`
/// - `` `monospace` ``
final RegExp _zenInlineTokenPattern = RegExp(
  r'(\*[^\s*](?:[^*\n]*?[^\s*])?\*|_[^\s_](?:[^_\n]*?[^\s_])?_|~[^\s~](?:[^~\n]*?[^\s~])?~|`[^`\n]+`)',
);

/// Custom [TextEditingController] that renders WhatsApp-style inline formatting
/// (`*bold*`, `_italic_`, `~strike~`, `` `mono` ``) live while typing.
///
/// Preserves exact 1:1 character length with [TextEditingValue.text] so cursor
/// positioning, selection handles, and Android IME composing stay rock-solid.
///
/// Delimiters (`*`, `_`, `~`, `` ` ``) automatically vanish visually once typed
/// or unfocused, and reappear subtly only when the user places their cursor
/// inside that formatted word to edit it.
class ZenRichTextEditingController extends TextEditingController {
  FocusNode? _focusNode;

  ZenRichTextEditingController({super.text, FocusNode? focusNode}) {
    if (focusNode != null) {
      attachFocusNode(focusNode);
    }
  }

  void attachFocusNode(FocusNode node) {
    if (_focusNode == node) return;
    _focusNode?.removeListener(_handleFocusChange);
    _focusNode = node;
    _focusNode!.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    notifyListeners();
  }

  @override
  void dispose() {
    _focusNode?.removeListener(_handleFocusChange);
    _focusNode = null;
    super.dispose();
  }

  bool _isEditingToken(int start, int end) {
    final hasFocus = _focusNode == null ? true : _focusNode!.hasFocus;
    if (!hasFocus) return false;
    final sel = value.selection;
    if (!sel.isValid) return false;
    if (!sel.isCollapsed) {
      return sel.start < end && sel.end > start;
    }
    // Hide delimiters right after typing the closing marker (cursor == end)
    // so `*satyam*` snaps cleanly to bold **satyam** immediately. Show subtle
    // delimiters when the user taps inside the formatted word to edit it.
    return sel.start >= start && sel.start < end;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final raw = value.text;
    if (raw.isEmpty) {
      return TextSpan(style: baseStyle, text: '');
    }

    // Respect active IME composing underline cleanly if present.
    final hasComposing = withComposing &&
        value.composing.isValid &&
        !value.composing.isCollapsed &&
        value.composing.start >= 0 &&
        value.composing.end <= raw.length;

    final children = <InlineSpan>[];
    int lastEnd = 0;

    void appendPlain(String segment, int startOffset) {
      if (segment.isEmpty) return;
      if (!hasComposing) {
        children.add(TextSpan(text: segment, style: baseStyle));
        return;
      }
      final segEnd = startOffset + segment.length;
      final compStart = value.composing.start;
      final compEnd = value.composing.end;
      if (compEnd <= startOffset || compStart >= segEnd) {
        children.add(TextSpan(text: segment, style: baseStyle));
        return;
      }
      final relStart = (compStart - startOffset).clamp(0, segment.length);
      final relEnd = (compEnd - startOffset).clamp(relStart, segment.length);
      if (relStart > 0) {
        children.add(
          TextSpan(text: segment.substring(0, relStart), style: baseStyle),
        );
      }
      if (relEnd > relStart) {
        children.add(
          TextSpan(
            text: segment.substring(relStart, relEnd),
            style: baseStyle.copyWith(decoration: TextDecoration.underline),
          ),
        );
      }
      if (relEnd < segment.length) {
        children.add(
          TextSpan(text: segment.substring(relEnd), style: baseStyle),
        );
      }
    }

    final baseColor = baseStyle.color ?? Colors.white;
    final visibleDelimiterStyle = baseStyle.copyWith(
      fontSize: ((baseStyle.fontSize ?? 16) * 0.62).clamp(9.5, 11.5),
      color: baseColor.withValues(alpha: 0.34),
      fontWeight: FontWeight.w400,
    );
    final hiddenDelimiterStyle = baseStyle.copyWith(
      fontSize: 0.01,
      letterSpacing: 0,
      color: Colors.transparent,
      fontWeight: FontWeight.w400,
    );

    for (final match in _zenInlineTokenPattern.allMatches(raw)) {
      if (match.start > lastEnd) {
        appendPlain(raw.substring(lastEnd, match.start), lastEnd);
      }
      final full = match.group(0)!;
      final marker = full[0];
      final inner = full.substring(1, full.length - 1);
      final delimiterStyle = _isEditingToken(match.start, match.end)
          ? visibleDelimiterStyle
          : hiddenDelimiterStyle;

      TextStyle innerStyle;
      switch (marker) {
        case '*':
          innerStyle = baseStyle.copyWith(
            fontWeight: FontWeight.w700,
            fontVariations: baseStyle.fontVariations != null
                ? const [FontVariation('wght', 700)]
                : null,
          );
          break;
        case '_':
          innerStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
          break;
        case '~':
          innerStyle = baseStyle.copyWith(
            decoration: TextDecoration.lineThrough,
            color: baseColor.withValues(alpha: 0.65),
          );
          break;
        case '`':
          innerStyle = baseStyle.copyWith(
            fontFamily: 'HeimatMono',
            fontSize: (baseStyle.fontSize ?? 16) * 0.90,
          );
          break;
        default:
          innerStyle = baseStyle;
      }

      children.add(TextSpan(text: marker, style: delimiterStyle));
      children.add(TextSpan(text: inner, style: innerStyle));
      children.add(TextSpan(text: marker, style: delimiterStyle));
      lastEnd = match.end;
    }

    if (lastEnd < raw.length) {
      appendPlain(raw.substring(lastEnd), lastEnd);
    }

    return TextSpan(style: baseStyle, children: children);
  }
}

/// Builds a read-only [TextSpan] with WhatsApp-style inline markers stripped
/// (`*bold*` -> **bold**, `_italic_` -> *italic*, `~strike~` -> ~~strike~~).
TextSpan buildZenFormattedTextSpan(String text, TextStyle baseStyle) {
  if (text.isEmpty) return TextSpan(text: '', style: baseStyle);
  final children = <InlineSpan>[];
  int lastEnd = 0;
  final baseColor = baseStyle.color ?? Colors.white;

  for (final match in _zenInlineTokenPattern.allMatches(text)) {
    if (match.start > lastEnd) {
      children.add(
        TextSpan(text: text.substring(lastEnd, match.start), style: baseStyle),
      );
    }
    final full = match.group(0)!;
    final marker = full[0];
    final inner = full.substring(1, full.length - 1);
    TextStyle innerStyle;
    switch (marker) {
      case '*':
        innerStyle = baseStyle.copyWith(
          fontWeight: FontWeight.w700,
          fontVariations: baseStyle.fontVariations != null
              ? const [FontVariation('wght', 700)]
              : null,
        );
        break;
      case '_':
        innerStyle = baseStyle.copyWith(fontStyle: FontStyle.italic);
        break;
      case '~':
        innerStyle = baseStyle.copyWith(
          decoration: TextDecoration.lineThrough,
          color: baseColor.withValues(alpha: 0.65),
        );
        break;
      case '`':
        innerStyle = baseStyle.copyWith(
          fontFamily: 'HeimatMono',
          fontSize: (baseStyle.fontSize ?? 15) * 0.90,
        );
        break;
      default:
        innerStyle = baseStyle;
    }
    children.add(TextSpan(text: inner, style: innerStyle));
    lastEnd = match.end;
  }

  if (lastEnd < text.length) {
    children.add(TextSpan(text: text.substring(lastEnd), style: baseStyle));
  }
  return TextSpan(style: baseStyle, children: children);
}
