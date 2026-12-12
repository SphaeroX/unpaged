import 'package:html/dom.dart' as dom;
import 'package:unpaged/features/ebook/domain/css_styles.dart';
import 'package:unpaged/features/ebook/domain/ebook_document.dart';
import 'package:unpaged/features/markdown/domain/markdown_document.dart';

/// The address of a picture: `src`, or `href`/`xlink:href` of an SVG image.
String? imageSource(dom.Element e) {
  final direct = e.attributes['src'] ?? e.attributes['href'];
  if (direct != null) return direct;
  for (final MapEntry(:key, :value) in e.attributes.entries) {
    if (key.toString().endsWith('href')) return value;
  }
  return null;
}

/// Turns the (X)HTML of eBook chapters into [EbookBlock]s.
///
/// Blanks are collapsed as a browser does, lists and quotes are flattened
/// into one block per item or paragraph, and every `id` becomes an anchor
/// `<chapter key>#<id>` for the block that holds it.
class HtmlBlockConverter {
  new({
    required this.blocks,
    required this.anchors,
    this.styles = CssStyles.none,
    this.resolveLink,
    this.resolveImage,
  });

  /// Blocks of the book; chapters are appended.
  final List<EbookBlock> blocks;
  final Map<String, int> anchors;
  final CssStyles styles;

  /// Link target of an `<a>` (`#chapter#id` or a web address); `null`
  /// for none.
  final String? Function(dom.Element a)? resolveLink;

  /// Image key of an `<img>` or SVG `<image>`; `null` if the book does not
  /// have the picture.
  final String? Function(dom.Element img)? resolveImage;

  String _key = '';
  final _pendingIds = <String>[];
  var _runs = <MdInline>[];
  var _heading = 0;
  var _listDepth = 0;
  var _quoteDepth = 0;
  var _center = false;
  String? _marker;
  var _itemStart = false;

  /// Inside a table cell, blocks only separate text.
  var _inline = false;

  /// Converts the body of [root] (a document or an element), whose links
  /// are addressed as [key].
  void addChapter(dom.Node root, String key) {
    _key = key;
    anchors.putIfAbsent(key, () => blocks.length);
    final body = root is dom.Document
        ? root.body ?? root.documentElement
        : root;
    if (body != null) _children(body, const MdInline(''));
    _flush();
    // Ids after the last text point to what follows the chapter.
    for (final id in _pendingIds) {
      anchors.putIfAbsent(id, () => blocks.length);
    }
    _pendingIds.clear();
  }

  void _children(dom.Node node, MdInline style) {
    for (final child in node.nodes) {
      _node(child, style);
    }
  }

  void _node(dom.Node node, MdInline style) {
    if (node is dom.Text) {
      final text = node.data.replaceAll(_whitespace, ' ');
      if (text.isNotEmpty) _add(style.withText(text));
    } else if (node is dom.Element) {
      _element(node, style);
    }
  }

  void _element(dom.Element e, MdInline inherited) {
    final tag = e.localName?.toLowerCase() ?? '';
    if (_skipped.contains(tag)) return;
    final css = styles.of(e);
    if (css.hidden) return;
    for (final id in [e.id, if (tag == 'a') e.attributes['name'] ?? '']) {
      if (id.isNotEmpty) _pendingIds.add('$_key#$id');
    }
    var style = inherited.copyWith(bold: css.bold, italic: css.italic);
    switch (tag) {
      case 'br':
        _add(style.withText('\n'));
      case 'img' || 'image':
        _image(e, style);
      case 'pre':
        _block(() {
          var code = e.text;
          if (code.endsWith('\n')) code = code.substring(0, code.length - 1);
          if (code.trim().isNotEmpty) {
            _emit(EbookBlock(EbookBlockKind.code, code: code));
          }
        });
      case 'hr':
        _block(() => _emit(const EbookBlock(EbookBlockKind.rule)));
      case 'table':
        if (_inline) return _children(e, style);
        _block(() => _emit(_table(e)));
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        _block(() {
          final saved = _heading;
          _heading = int.parse(tag.substring(1));
          _withCenter(css, () => _children(e, style));
          _flush();
          _heading = saved;
        });
      case 'ul' || 'ol':
        _block(() {
          _listDepth++;
          var number = int.tryParse(e.attributes['start'] ?? '') ?? 1;
          for (final child in e.nodes) {
            if (child is dom.Element && child.localName == 'li') {
              _marker = tag == 'ol' ? '${number++}.' : null;
              _itemStart = true;
              _element(child, style);
              _flush();
              _itemStart = false;
            } else {
              _node(child, style);
            }
          }
          _flush();
          _listDepth--;
        });
      case 'li' when _listDepth == 0:
        _block(() {
          _listDepth = 1;
          _marker = null;
          _itemStart = true;
          _children(e, style);
          _flush();
          _itemStart = false;
          _listDepth = 0;
        });
      case 'blockquote':
        _block(() {
          _quoteDepth++;
          _withCenter(css, () => _children(e, style));
          _flush();
          _quoteDepth--;
        });
      case 'dd':
        _block(() {
          _listDepth++;
          _children(e, style);
          _flush();
          _listDepth--;
        });
      case 'dt':
        _block(() => _children(e, style.copyWith(bold: true)));
      case 'b' || 'strong':
        _children(e, style.copyWith(bold: css.bold ?? true));
      case 'i' || 'em' || 'cite' || 'dfn' || 'var':
        _children(e, style.copyWith(italic: css.italic ?? true));
      case 's' || 'strike' || 'del':
        _children(e, style.copyWith(strike: true));
      case 'code' || 'tt' || 'kbd' || 'samp':
        _children(e, style.copyWith(code: true));
      case 'a':
        final link = resolveLink?.call(e);
        if (link != null) style = style.copyWith(link: link);
        _children(e, style);
      default:
        if (_blockTags.contains(tag)) {
          final align = tag == 'center'
              ? const CssStyle(center: true).merge(css)
              : css;
          _block(() => _withCenter(align, () => _children(e, style)));
        } else {
          _children(e, style);
        }
    }
  }

  /// Runs [body] as a block of its own: text before and after it ends up
  /// in separate blocks. Inside table cells blocks are only separated.
  void _block(void Function() body) {
    if (_inline) {
      _add(const MdInline(' '));
      body();
      _add(const MdInline(' '));
      return;
    }
    _flush();
    body();
    _flush();
  }

  void _withCenter(CssStyle css, void Function() body) {
    final saved = _center;
    if (css.center != null) _center = css.center!;
    body();
    _flush();
    _center = saved;
  }

  void _image(dom.Element e, MdInline style) {
    final alt = (e.attributes['alt'] ?? e.attributes['title'] ?? '').trim();
    final key = resolveImage?.call(e);
    if (key == null || _inline) {
      if (alt.isNotEmpty) _add(style.copyWith(italic: true).withText(alt));
      return;
    }
    _flush();
    _emit(
      EbookBlock(
        EbookBlockKind.image,
        image: key,
        inlines: [if (alt.isNotEmpty) MdInline(alt)],
      ),
    );
  }

  EbookBlock _table(dom.Element table) {
    final rows = <List<MdCell>>[];
    void collect(dom.Element node) {
      for (final child in node.children) {
        final tag = child.localName;
        if (tag == 'tr') {
          rows.add([
            for (final cell in child.children)
              if (cell.localName == 'td' || cell.localName == 'th')
                MdCell(_cellText(cell)),
          ]);
        } else if (tag != 'table') {
          collect(child);
        }
      }
    }

    collect(table);
    final width = rows.fold(0, (w, r) => r.length > w ? r.length : w);
    final filled = [
      for (final row in rows)
        [...row, for (var i = row.length; i < width; i++) const MdCell([])],
    ];
    return EbookBlock(
      EbookBlockKind.table,
      table: MdTable(
        header: filled.isEmpty ? const [] : filled.first,
        rows: filled.skip(1).toList(),
      ),
    );
  }

  List<MdInline> _cellText(dom.Element cell) {
    final savedRuns = _runs;
    final savedInline = _inline;
    _runs = [];
    _inline = true;
    _children(cell, const MdInline(''));
    final runs = _normalize(_runs);
    _runs = savedRuns;
    _inline = savedInline;
    return runs;
  }

  void _add(MdInline run) {
    if (_runs.isNotEmpty && _runs.last.sameStyle(run)) {
      _runs.last = _runs.last.withText(_runs.last.text + run.text);
    } else {
      _runs.add(run);
    }
  }

  /// Ends the current text block, if it has any text.
  void _flush() {
    if (_inline) return;
    final runs = _normalize(_runs);
    _runs = [];
    if (runs.isEmpty) return;
    final inList = _listDepth > 0;
    _emit(
      EbookBlock(
        _heading > 0
            ? EbookBlockKind.heading
            : inList
            ? EbookBlockKind.listItem
            : EbookBlockKind.paragraph,
        inlines: runs,
        level: _heading,
        indent: _listDepth,
        quoteDepth: _quoteDepth,
        marker: inList && _itemStart ? _marker : null,
        continued: inList && !_itemStart,
        center: _center,
      ),
    );
    _itemStart = false;
  }

  void _emit(EbookBlock block) {
    for (final id in _pendingIds) {
      anchors.putIfAbsent(id, () => blocks.length);
    }
    _pendingIds.clear();
    blocks.add(block);
  }

  /// Blanks as a browser shows them: one between words, none at the edges
  /// and around line breaks.
  static List<MdInline> _normalize(List<MdInline> runs) {
    final out = <MdInline>[];
    var blank = true;
    for (final run in runs) {
      var text = run.text.replaceAll(_blankAroundBreak, '\n');
      if (blank) text = text.replaceFirst(_leadingBlank, '');
      if (text.isEmpty) continue;
      blank = text.endsWith(' ') || text.endsWith('\n');
      final next = run.withText(text);
      if (out.isNotEmpty && out.last.sameStyle(next)) {
        out.last = out.last.withText(out.last.text + text);
      } else {
        out.add(next);
      }
    }
    while (out.isNotEmpty) {
      final trimmed = out.last.text.trimRight();
      if (trimmed.isNotEmpty) {
        out.last = out.last.withText(trimmed);
        break;
      }
      out.removeLast();
    }
    return out;
  }
}

final _whitespace = RegExp(r'[ \t\n\r\f]+');
final _blankAroundBreak = RegExp(r' *\n *');
final _leadingBlank = RegExp(r'^[ \n]+');

const _skipped = {'head', 'script', 'style', 'title', 'noscript', 'template'};

const _blockTags = {
  'html',
  'body',
  'p',
  'div',
  'section',
  'article',
  'aside',
  'header',
  'footer',
  'main',
  'nav',
  'figure',
  'figcaption',
  'center',
  'address',
  'details',
  'summary',
  'dl',
  'li',
  'caption',
};
