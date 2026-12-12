import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;

/// The few CSS properties the reader honours: emphasis, centring and
/// hidden elements. `null` means "not set here".
@immutable
class CssStyle {
  const new({this.bold, this.italic, this.center, this.hidden = false});

  /// Reads declarations like `font-style: italic; text-align: center`.
  factory declarations(String css) {
    bool? bold;
    bool? italic;
    bool? center;
    var hidden = false;
    for (final declaration in css.split(';')) {
      final colon = declaration.indexOf(':');
      if (colon < 0) continue;
      final property = declaration.substring(0, colon).trim().toLowerCase();
      final value = declaration
          .substring(colon + 1)
          .replaceAll('!important', '')
          .trim()
          .toLowerCase();
      switch (property) {
        case 'font-style':
          italic = value == 'italic' || value == 'oblique';
        case 'font-weight':
          final weight = int.tryParse(value);
          bold = weight != null
              ? weight >= 600
              : value == 'bold' || value == 'bolder';
        case 'text-align':
          center = value == 'center';
        case 'display':
          hidden = value == 'none';
      }
    }
    return CssStyle(bold: bold, italic: italic, center: center, hidden: hidden);
  }

  final bool? bold;
  final bool? italic;
  final bool? center;
  final bool hidden;

  /// [other] wins where it sets a property.
  CssStyle merge(CssStyle other) => CssStyle(
    bold: other.bold ?? bold,
    italic: other.italic ?? italic,
    center: other.center ?? center,
    hidden: hidden || other.hidden,
  );
}

/// Class rules of a book's style sheets (`.kursiv`, `span.fett`).
@immutable
class CssStyles {
  /// Collects the class rules of [css]; other selectors are ignored.
  factory parse(String css) => none._withSheet(css);

  const new _(this._rules);

  static const none = CssStyles._({});

  /// Selector (`.class` or `tag.class`) → style.
  final Map<String, CssStyle> _rules;

  /// These rules plus those of [css] (later rules win).
  CssStyles add(String css) => _withSheet(css);

  CssStyles _withSheet(String css) {
    final rules = Map<String, CssStyle>.of(_rules);
    final text = css.replaceAll(_comment, ' ');
    for (final match in _rule.allMatches(text)) {
      final style = CssStyle.declarations(match[2]!);
      for (final selector in match[1]!.split(',')) {
        // Only the element the rule applies to, without its ancestors.
        final last = selector.trim().split(_combinator).last;
        if (!_classSelector.hasMatch(last)) continue;
        final key = last.toLowerCase();
        rules[key] = (rules[key] ?? const CssStyle()).merge(style);
      }
    }
    return CssStyles._(rules);
  }

  /// The style of [e] from its classes and its `style` attribute.
  CssStyle of(dom.Element e) {
    var style = const CssStyle();
    final tag = e.localName?.toLowerCase() ?? '';
    if (_rules.isNotEmpty) {
      for (final name in e.className.split(_spaces)) {
        if (name.isEmpty) continue;
        final cls = name.toLowerCase();
        if (_rules['.$cls'] case final s?) style = style.merge(s);
        if (_rules['$tag.$cls'] case final s?) style = style.merge(s);
      }
    }
    if (e.attributes['style'] case final inline?) {
      style = style.merge(CssStyle.declarations(inline));
    }
    return style;
  }
}

final _comment = RegExp(r'/\*[\s\S]*?\*/');
final _rule = RegExp(r'([^{}]+)\{([^{}]*)\}');
final _combinator = RegExp(r'[\s>+~]+');
final _classSelector = RegExp(r'^[a-zA-Z0-9]*\.[\w-]+$');
final _spaces = RegExp(r'\s+');
