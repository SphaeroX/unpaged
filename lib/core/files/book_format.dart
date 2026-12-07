/// The kinds of documents the library holds.
enum BookFormat {
  pdf('pdf', ['pdf']),
  markdown('md', ['md', 'markdown', 'mdown', 'mkd']);

  new(this.extension, this.extensions);

  /// Extension of the app's own copy: `books/<sha256>.<extension>`.
  final String extension;

  /// File name extensions (lower case) that stand for this format.
  final List<String> extensions;

  /// The format of a file called [name], judged by its extension; `null`
  /// if the app does not know it.
  static BookFormat? fromFileName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0) return null;
    final extension = name.substring(dot + 1).toLowerCase();
    for (final format in values) {
      if (format.extensions.contains(extension)) return format;
    }
    return null;
  }
}
