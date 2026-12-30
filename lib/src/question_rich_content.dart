import 'dart:async' show scheduleMicrotask;
import 'dart:math' show min;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_math_fork/flutter_math.dart';

class QuestionRichContent extends StatelessWidget {
  const QuestionRichContent({
    required this.value,
    this.text,
    this.showText = true,
    this.textStyle,
    this.imageHeight = 220,
    this.imageFit = BoxFit.contain,
    this.spacing = 10,
    this.imageUrls,
    this.shrinkWrap = false,
    super.key,
  });

  final Object? value;
  final String? text;
  final bool showText;
  final TextStyle? textStyle;

  /// Soft max height for network images. Height always follows aspect ratio;
  /// this only caps extremely tall assets. Pass a large value to effectively
  /// disable the cap (quiz stems).
  final double imageHeight;
  final BoxFit imageFit;
  final double spacing;
  final List<String>? imageUrls;

  /// Sizes the content to its text and images instead of filling the
  /// available width, which suits chips and other inline containers.
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final images = imageUrls ?? extractQuestionImageUrls(value);
    final sourceText = text ?? (value is String ? value! as String : '');
    final html = showText ? _stripImages(sourceText, images) : '';
    // Plain stems/options skip the HTML/LaTeX pipeline (big win on SKD lists).
    final plainFastPath = showText && html.isNotEmpty && !_needsRichParse(html);
    final spans = !showText || plainFastPath
        ? const <InlineSpan>[]
        : _htmlToSpans(html, textStyle);
    final hasText = plainFastPath
        ? html.trim().isNotEmpty
        : spans.any((span) {
            if (span is TextSpan) {
              return (span.text?.trim().isNotEmpty ?? false) ||
                  (span.children?.isNotEmpty ?? false);
            }
            return true;
          });
    if (!hasText && images.isEmpty) return const SizedBox.shrink();

    Widget content(double imageWidth) {
      final Widget body = plainFastPath
          ? Text(
              html,
              style: textStyle,
              textAlign: TextAlign.left,
              softWrap: true,
              overflow: TextOverflow.visible,
            )
          : _spansToWidgets(spans, textStyle, maxWidth: imageWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (hasText)
            shrinkWrap ? body : SizedBox(width: double.infinity, child: body),
          for (var index = 0; index < images.length; index++) ...<Widget>[
            if (hasText || index > 0) SizedBox(height: spacing),
            _ResponseNetworkImage(
              url: images[index],
              width: imageWidth,
              maxHeight: imageHeight,
              compact: shrinkWrap,
            ),
          ],
        ],
      );
    }

    if (shrinkWrap) return content(min(imageHeight * 2, 240));

    return LayoutBuilder(
      builder: (context, constraints) => content(
        constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width,
      ),
    );
  }

  String _stripImages(String html, List<String> images) {
    final withoutImages = html
        .replaceAll(RegExp(r'<img\b[^>]*>', caseSensitive: false), '')
        .replaceAll(RegExp(r'!\[[^\]]*\]\([^)]+\)'), '');
    final directImages = extractQuestionImageUrls(withoutImages);
    final bareReference = withoutImages.trim();
    final hidesDirectUrl =
        (directImages.length == 1 && bareReference == directImages.first) ||
        (images.length == 1 && _looksLikeImageReference(bareReference));
    return hidesDirectUrl ? '' : withoutImages;
  }

  bool _looksLikeImageReference(String value) => RegExp(
    r'^(?:https?:)?//|^/|\.(?:avif|bmp|gif|jpe?g|png|webp)(?:[?#].*)?$',
    caseSensitive: false,
  ).hasMatch(value);
}

/// Network image with CDN-safe headers + tap-to-retry.
///
/// Sizes to the decoded aspect ratio (width-first). Never paints a tall empty
/// letterbox — that was the quiz "space kosong" bug.
class _ResponseNetworkImage extends StatefulWidget {
  const _ResponseNetworkImage({
    required this.url,
    required this.width,
    required this.maxHeight,
    this.compact = false,
  });

  final String url;
  final double width;
  final double maxHeight;
  final bool compact;

  @override
  State<_ResponseNetworkImage> createState() => _ResponseNetworkImageState();
}

class _ResponseNetworkImageState extends State<_ResponseNetworkImage> {
  static const Map<String, String> _headers = <String, String>{
    // Some CDNs/WAFs reject Dart's default User-Agent.
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
    'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
  };

  int _generation = 0;
  double? _aspectRatio;
  double? _naturalWidth;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  @override
  void initState() {
    super.initState();
    _resolveSize();
  }

  @override
  void didUpdateWidget(covariant _ResponseNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url || oldWidget.width != widget.width) {
      _aspectRatio = null;
      _naturalWidth = null;
      _resolveSize();
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  void _detach() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  void _resolveSize() {
    _detach();
    final provider = NetworkImage(widget.url, headers: _headers);
    final stream = provider.resolve(const ImageConfiguration());
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (w <= 0 || h <= 0) return;
        if (!mounted) return;
        setState(() {
          _aspectRatio = w / h;
          _naturalWidth = w;
        });
        stream.removeListener(listener);
        if (identical(_listener, listener)) {
          _stream = null;
          _listener = null;
        }
      },
      onError: (_, _) {
        stream.removeListener(listener);
        if (identical(_listener, listener)) {
          _stream = null;
          _listener = null;
        }
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  double get _displayHeight {
    final ratio = _aspectRatio;
    if (ratio == null || ratio <= 0) {
      return widget.compact ? min(72, widget.maxHeight) : 72;
    }
    // Match the website's `w-auto max-w-full`: small answer images keep their
    // intrinsic CSS size instead of being stretched to the full option width.
    // This is especially noticeable on IPDN session 1 question 24.
    final targetWidth = _naturalWidth == null
        ? widget.width
        : min(widget.width, _naturalWidth!);
    final natural = targetWidth / ratio;
    return natural.clamp(1.0, widget.maxHeight);
  }

  double get _displayWidth {
    final ratio = _aspectRatio;
    if (ratio == null || ratio <= 0) return widget.width;
    final height = _displayHeight;
    final widthForMaxHeight = height * ratio;
    final maxWidth = _naturalWidth == null
        ? widget.width
        : min(widget.width, _naturalWidth!);
    return widthForMaxHeight < maxWidth ? widthForMaxHeight : maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    final height = _displayHeight;
    final width = _displayWidth;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: Image.network(
          widget.url,
          key: ValueKey<String>('${widget.url}#$_generation'),
          width: width,
          height: height,
          fit: BoxFit.fill,
          gaplessPlayback: true,
          headers: _headers,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            final expected = progress.expectedTotalBytes;
            return SizedBox(
              width: width,
              height: height,
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: expected == null
                        ? null
                        : progress.cumulativeBytesLoaded / expected,
                  ),
                ),
              ),
            );
          },
          errorBuilder: (context, error, _) => Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                setState(() {
                  _generation += 1;
                  _aspectRatio = null;
                  _naturalWidth = null;
                });
                _resolveSize();
              },
              child: SizedBox(
                width: widget.width,
                height: 72,
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.broken_image_outlined,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      SizedBox(width: 8),
                      if (!widget.compact) ...<Widget>[
                        const Text('Gambar gagal dimuat'),
                        SizedBox(width: 6),
                      ],
                      Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

List<InlineSpan> _htmlToSpans(String raw, TextStyle? base) {
  // Decode first so `&lt;br&gt;` becomes real `<br>` and is parsed as a break.
  final cleaned = _spaceBeforeNumberedItems(
    _normalizeBreakTags(_decodeEntities(raw.trim())),
  );
  if (cleaned.isEmpty) return const <InlineSpan>[];

  // Fast path: no HTML tags → still honor markdown **bold** / *italic* / lists
  // and KaTeX-style `$...$` / `$$...$$` (web FillInTheBlank parity).
  if (!RegExp(r'<[a-zA-Z/]').hasMatch(cleaned)) {
    return _markdownToSpans(_normalizeMarkdownLists(cleaned.trim()), base);
  }

  final spans = <InlineSpan>[];
  final tagRe = RegExp(r'<(/?)([a-zA-Z0-9]+)([^>]*)>', caseSensitive: false);
  var cursor = 0;
  var bold = 0;
  var italic = 0;
  var listIndex = 0;
  var inOrderedList = false;
  var inListItem = false;

  void pushBreak({int count = 1, bool force = false}) {
    if (spans.isEmpty || count <= 0) return;
    if (force) {
      spans.add(TextSpan(text: '\n' * count, style: base));
      return;
    }
    // Count trailing newlines across the end of the span list, then top up.
    var existing = 0;
    scan:
    for (var i = spans.length - 1; i >= 0; i--) {
      final span = spans[i];
      if (span is! TextSpan) break;
      final text = span.text ?? '';
      if (text.isEmpty) continue;
      for (var c = text.length - 1; c >= 0; c--) {
        if (text[c] != '\n') break scan;
        existing += 1;
        if (existing >= count) break scan;
      }
    }
    final need = count - existing;
    if (need > 0) {
      spans.add(TextSpan(text: '\n' * need, style: base));
    }
  }

  void pushText(String text) {
    if (text.isEmpty) return;
    // Entities already decoded on [cleaned]; still normalize any residual breaks.
    var decoded = _normalizeMarkdownLists(_normalizeBreakTags(text));
    if (decoded.isEmpty) return;

    // Force visible gap before "1. " / "2. " … (chunk start + mid-text).
    if (spans.isNotEmpty && _numberedItemStart.hasMatch(decoded)) {
      pushBreak(count: 2);
    }
    decoded = decoded.replaceAllMapped(
      _numberedItemAfterNewline,
      (match) => '\n\n${match.group(1)}',
    );

    final localBase = (base ?? const TextStyle()).copyWith(
      fontWeight: bold > 0 ? FontWeight.w700 : base?.fontWeight,
      fontStyle: italic > 0 ? FontStyle.italic : base?.fontStyle,
      // Stem/pembahasan: never paint underlines (CMS often wraps KaTeX in <u>).
      decoration: TextDecoration.none,
      decorationColor: const Color(0x00000000),
    );
    spans.addAll(_markdownToSpans(decoded, localBase));
  }

  for (final match in tagRe.allMatches(cleaned)) {
    if (match.start > cursor) {
      pushText(cleaned.substring(cursor, match.start));
    }
    cursor = match.end;

    final closing = match.group(1) == '/';
    final tag = (match.group(2) ?? '').toLowerCase();

    switch (tag) {
      case 'br':
        // Each <br> is a hard line break. `<br><br>` → blank line.
        // If next visible text is a numbered item, add one extra gap.
        final after = cleaned
            .substring(cursor)
            .replaceFirst(RegExp(r'^(\s|&nbsp;)*', caseSensitive: false), '');
        final nextIsNumbered = RegExp(
          r'^(?:</?(?:span|strong|b|em|i|u|font)[^>]*>)*\s*\d+\.',
          caseSensitive: false,
        ).hasMatch(after);
        pushBreak(count: nextIsNumbered ? 2 : 1, force: true);
      case 'p':
      case 'div':
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        if (closing) {
          pushBreak(count: 2);
        } else if (spans.isNotEmpty) {
          pushBreak(count: 2);
        }
      case 'strong':
      case 'b':
        bold += closing ? -1 : 1;
        if (bold < 0) bold = 0;
      case 'em':
      case 'i':
        italic += closing ? -1 : 1;
        if (italic < 0) italic = 0;
      case 'u':
        // Quiz stems/pembahasan often wrap KaTeX in <u> from CMS exports.
        // Keep inner text; never paint underlines under formulas.
        break;
      case 'ul':
      case 'ol':
        if (closing) {
          listIndex = 0;
          inOrderedList = false;
          pushBreak();
        } else {
          listIndex = 0;
          inOrderedList = tag == 'ol';
          if (spans.isNotEmpty) pushBreak();
        }
      case 'li':
        if (closing) {
          inListItem = false;
          pushBreak(count: inOrderedList ? 2 : 1);
        } else {
          // Extra blank line above numbered items so 1. 2. … tidak dempet.
          if (spans.isNotEmpty && !inListItem) {
            pushBreak(count: inOrderedList ? 2 : 1);
          }
          inListItem = true;
          listIndex += 1;
          pushText(inOrderedList ? '$listIndex. ' : '• ');
        }
      case 'span':
      case 'font':
      case 'a':
        // Keep inner text; ignore presentational wrappers.
        break;
      default:
        break;
    }
  }

  if (cursor < cleaned.length) {
    pushText(cleaned.substring(cursor));
  }

  // Trim trailing newlines from the last span.
  while (spans.isNotEmpty) {
    final last = spans.last;
    if (last is! TextSpan) break;
    final text = last.text ?? '';
    if (text.isEmpty) {
      spans.removeLast();
      continue;
    }
    final trimmed = text.replaceFirst(RegExp(r'\n+$'), '');
    if (trimmed == text) break;
    spans.removeLast();
    if (trimmed.isNotEmpty) {
      spans.add(TextSpan(text: trimmed, style: last.style));
    }
  }

  return spans;
}

String _decodeEntities(String input) {
  return input
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&ast;', '*')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAllMapped(RegExp(r'&#(\d+);'), (match) {
        final code = int.tryParse(match.group(1) ?? '');
        if (code == null) return match.group(0)!;
        return String.fromCharCode(code);
      })
      .replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (match) {
        final code = int.tryParse(match.group(1) ?? '', radix: 16);
        if (code == null) return match.group(0)!;
        return String.fromCharCode(code);
      })
      .replaceAll(RegExp(r'[ \t\f\v]+'), ' ');
}

/// Turn `<br>` / `<br/>` into real newlines (after entity decode).
String _normalizeBreakTags(String input) {
  if (input.isEmpty) return input;
  return input.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
}

// "1." / "1. " / "12. foo" — space after dot optional (CMS often wraps "1." in <strong>).
final RegExp _numberedItemStart = RegExp(r'^\s*\d+\.(?:\s|$)');
final RegExp _numberedItemAfterNewline = RegExp(r'\n([ \t]*\d+\.(?:\s|$))');

/// Insert blank space before numbered lines (`1. ` / `2. ` …).
/// Handles plain newlines and HTML `<br>` so pembahasan lists aren't cramped.
String _spaceBeforeNumberedItems(String input) {
  if (input.isEmpty) return input;
  var out = input;
  // `<br>2. …` → `<br><br>2. …` (also after closing inline tags).
  out = out.replaceAllMapped(
    RegExp(
      r'(<br\s*/?>)(\s*(?:</?(?:span|strong|b|em|i|u|font)[^>]*>\s*)*)(?=\d+\.)',
      caseSensitive: false,
    ),
    (match) => '${match.group(1)}<br>${match.group(2) ?? ''}',
  );
  // newline then `2. …` → blank line before number
  out = out.replaceAllMapped(
    RegExp(r'(^|[^\n])\n([ \t]*\d+\.(?:\s|$))'),
    (match) => '${match.group(1)}\n\n${match.group(2)}',
  );
  return out;
}

/// Convert markdown list markers (`- item`) to bullets; drop `---` rules.
String _normalizeMarkdownLists(String input) {
  if (input.isEmpty) return input;
  var out = input.replaceAllMapped(
    RegExp(r'^[ \t]*---+[ \t]*$', multiLine: true),
    (_) => '',
  );
  // Line-start list markers: "- ", "* ", "+ ", en-dash → "• "
  out = out.replaceAllMapped(
    RegExp(r'(^|\n)[ \t]*[-*+\u2013\u2014][ \t]+', multiLine: true),
    (match) => '${match.group(1)}• ',
  );
  // Leftover markers after collapsed newlines (e.g. ": - Item").
  out = out.replaceAllMapped(
    RegExp(r'([:.;!?])[ \t]+[-*+\u2013\u2014][ \t]+'),
    (match) => '${match.group(1)} ',
  );
  // Ensure blank line before numbered items (1. 2. …) so they aren't cramped.
  out = _spaceBeforeNumberedItems(out);
  return out.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// Web parity: remark-math + rehype-katex delimiters.
/// - `$...$` / `\(...\)` → inline
/// - `$$...$$` / `\[...\]` → display
final RegExp _latexChunkRe = RegExp(
  r'\$\$([\s\S]+?)\$\$'
  r'|\$((?:\\.|[^$\\])+?)\$'
  r'|\\\(([\s\S]+?)\\\)'
  r'|\\\[([\s\S]+?)\\\]',
);

/// Bare TeX commands that often appear without `$` after bad CMS exports.
final RegExp _bareLatexCommandRe = RegExp(
  r'\\(div|times|cdot|frac|sqrt|pm|mp|le|leq|ge|geq|ne|neq|approx|infty|'
  r'sum|prod|int|alpha|beta|gamma|theta|pi|left|right|overline|underline|'
  r'text|mathrm|mathbf|mathbb|mid|in|notin|begin|end|vec|perp|to|'
  r'rightarrow|leftarrow|quad|qquad|cdotp|ast)\b',
);

bool _containsLatexDelimiter(String raw) {
  return raw.contains(r'$') || raw.contains(r'\(') || raw.contains(r'\[');
}

/// Markdown markers used by web quiz stems: `**bold**`, `*italic*`, `__bold__`, `_italic_`.
/// Also splits KaTeX `$...$` / `$$...$$` like web FillInTheBlank.
List<InlineSpan> _markdownToSpans(String raw, TextStyle? base) {
  if (raw.isEmpty) return const <InlineSpan>[];
  final prepared = _prepareLatexSource(raw);
  if (!_containsLatexDelimiter(prepared)) {
    return _plainMarkdownToSpans(prepared, base);
  }

  final spans = <InlineSpan>[];
  var cursor = 0;
  for (final match in _latexChunkRe.allMatches(prepared)) {
    if (match.start > cursor) {
      spans.addAll(
        _plainMarkdownToSpans(prepared.substring(cursor, match.start), base),
      );
    }
    final displayTex = match.group(1) ?? match.group(4);
    final inlineTex = match.group(2) ?? match.group(3);
    final tex = _normalizeTexBody((displayTex ?? inlineTex ?? '').trim());
    final isDisplay = displayTex != null;
    if (tex.isEmpty) {
      spans.add(TextSpan(text: match.group(0), style: base));
    } else {
      // `$Nilai p$` / `$Nilaip$` → prose "Nilai" + math `p` (math mode
      // collapses spaces so "Nilai p" looks like "Nilaip").
      spans.addAll(_spansForTexChunk(tex, base, display: isDisplay));
    }
    cursor = match.end;
  }
  if (cursor < prepared.length) {
    spans.addAll(_plainMarkdownToSpans(prepared.substring(cursor), base));
  }
  return spans.isEmpty ? _plainMarkdownToSpans(prepared, base) : spans;
}

/// Decode katex HTML annotations, fix over-escaped TeX, wrap bare formulas.
String _prepareLatexSource(String raw) {
  var out = raw;
  // JSON/CMS payloads sometimes retain two slashes before TeX commands
  // (`\\frac`, `\\le`, …). Normalize before bare-command wrapping.
  out = out.replaceAllMapped(
    RegExp(
      r'\\\\(div|times|cdot|frac|sqrt|pm|mp|le|leq|ge|geq|ne|neq|approx|infty|'
      r'sum|prod|int|alpha|beta|gamma|theta|pi|left|right|overline|underline|'
      r'text|mathrm|mathbf|mathbb|mid|in|notin|begin|end|vec|perp|to|'
      r'rightarrow|leftarrow|quad|qquad|cdotp|ast)\b',
    ),
    (match) => '\\${match.group(1)}',
  );
  // Pre-rendered KaTeX HTML → recover TeX from <annotation>.
  if (out.contains('katex') && out.contains('<annotation')) {
    out = out.replaceAllMapped(
      RegExp(
        r'<span[^>]*class="[^"]*katex[^"]*"[^>]*>[\s\S]*?'
        r'<annotation[^>]*>([\s\S]*?)</annotation>[\s\S]*?</span>',
        caseSensitive: false,
      ),
      (match) {
        final tex = _normalizeTexBody((match.group(1) ?? '').trim());
        if (tex.isEmpty) return match.group(0)!;
        return '\$$tex\$';
      },
    );
  }

  // CMS sometimes opens matrix math with one `$` and closes with `$$`, e.g.
  // `$B = \begin{pmatrix}...\end{pmatrix}$$`. Repair it before environment
  // wrapping, otherwise the remaining dollar makes the entire sentence raw.
  out = _repairMalformedMatrixDelimiters(out);
  out = _repairBareVectorExpressions(out);
  // CMS writing notes often ship broken:
  // `$$\begin{aligned}...$$ Substitusi:$$\n\begin{aligned}...$$`
  // Flatten aligned/align blocks to simple `$$...$$` lines first.
  out = _normalizeAlignedEnvironments(out);
  out = _wrapBareLatexEnvironments(out);
  out = _cleanupOrphanDisplayDollars(out);
  // "Nilai$p$" / "fungsi$f(x)$" → keep prose outside math delimiters.
  out = out.replaceAllMapped(
    RegExp(r'([A-Za-zÀ-ÿ]{2,})\$'),
    (match) => '${match.group(1)} \$',
  );
  // CMS glue: `$Nilaip$` / `$nilaip$` (Nilai + $p$) → `Nilai $p$`.
  out = _splitGluedProseVariableMath(out);
  // Bare `\frac{…}{…}` (and `f(x)=\frac{…}{…}`) outside `$…$`.
  out = _wrapBareTexInProse(out);

  // Still have bare commands outside existing `$…$` (e.g. `\le` after a
  // wrapped frac, or a full set-builder option). Keep wrapping those.
  if (_hasBareLatexOutsideMath(out)) {
    out = _wrapBareTexInProse(out);
  }

  if (!_hasBareLatexOutsideMath(out)) {
    return out;
  }

  // No `$...$` but has `\div` / `\frac` etc., or leftover bare ops in prose.
  final withoutMath = out.replaceAll(_latexChunkRe, ' ');
  final withoutCommands = withoutMath.replaceAll(_bareLatexCommandRe, ' ');
  final proseWords = RegExp(
    r'[A-Za-zÀ-ÿ]{2,}',
  ).allMatches(withoutCommands).length;
  if (_containsLatexDelimiter(out) || proseWords >= 2) {
    // Mixed sentence → unicode leftover operators so `\le` never shows raw.
    return _texToPlainFallbackOutsideMath(out);
  }
  // Pure formula chunk → inline math.
  return '\$${_normalizeTexBody(out)}\$';
}

bool _hasBareLatexOutsideMath(String raw) {
  final withoutMath = raw.replaceAll(_latexChunkRe, ' ');
  return _bareLatexCommandRe.hasMatch(withoutMath);
}

/// Apply [_texToPlainFallback] only to prose segments outside `$…$`.
String _texToPlainFallbackOutsideMath(String raw) {
  final buf = StringBuffer();
  var cursor = 0;
  for (final match in _latexChunkRe.allMatches(raw)) {
    if (match.start > cursor) {
      buf.write(_texToPlainFallback(raw.substring(cursor, match.start)));
    }
    buf.write(match.group(0));
    cursor = match.end;
  }
  if (cursor < raw.length) {
    buf.write(_texToPlainFallback(raw.substring(cursor)));
  }
  return buf.toString();
}

String _repairMalformedMatrixDelimiters(String raw) {
  if (!raw.contains(r'\begin{') || !raw.contains(r'\end{')) return raw;
  return raw.replaceAllMapped(
    RegExp(
      r'\$([^$]*?\\begin\{[pbvVB]?matrix\}[^$]*?'
      r'\\end\{[pbvVB]?matrix\})\s*\$\$',
    ),
    (match) {
      final body = match.group(1) ?? '';
      if (body.isEmpty) return match.group(0) ?? '';
      return '\$${body.trim()}\$';
    },
  );
}

String _repairBareVectorExpressions(String raw) {
  var out = raw;
  // A trailing lone `$` commonly arrives after an undelimited vector sum.
  out = out.replaceAllMapped(
    RegExp(
      r'(\\vec\{[^{}]+\}\s*\+\s*\\vec\{[^{}]+\}\s*\+\s*'
      r'\\vec\{[^{}]+\})\s*\$',
    ),
    (match) => '\$${match.group(1)}\$',
  );
  // Orthogonality expressions are often exported without any delimiters.
  out = out.replaceAllMapped(
    RegExp(r'(?<!\$)(\\vec\{[^{}]+\}\s*\\perp\s*\\vec\{[^{}]+\})(?!\$)'),
    (match) => '\$${match.group(1)}\$',
  );
  return out;
}

/// Only known Indonesian stem words — avoids `$Nilai$` → `Nila $i$`.
const Set<String> _gluedProseMathWords = <String>{
  'nilai',
  'titik',
  'fungsi',
  'grafik',
  'persamaan',
  'variabel',
  'jawaban',
  'hasil',
  'rumus',
  'bilangan',
};

/// `$Nilaip$` / `$Nilai p$` → `Nilai $p$` when base word is a known stem noun.
String _splitGluedProseVariableMath(String raw) {
  return raw.replaceAllMapped(RegExp(r'\$([A-Za-zÀ-ÿ]{3,})\s*([a-zA-Z])\$'), (
    match,
  ) {
    final word = match.group(1) ?? '';
    final variable = match.group(2) ?? '';
    if (word.isEmpty || variable.isEmpty) return match.group(0) ?? '';
    if (!_gluedProseMathWords.contains(word.toLowerCase())) {
      return match.group(0) ?? '';
    }
    return '$word \$$variable\$';
  });
}

/// Render one `$…$` body; split glued prose+var so Math doesn't italicize "Nilaip".
List<InlineSpan> _spansForTexChunk(
  String tex,
  TextStyle? base, {
  required bool display,
}) {
  final glued =
      RegExp(r'^([A-Za-zÀ-ÿ]{3,})\s+([a-zA-Z])$').firstMatch(tex) ??
      RegExp(r'^([A-Za-zÀ-ÿ]{3,})([a-zA-Z])$').firstMatch(tex);
  if (glued != null && !tex.contains(r'\')) {
    final word = glued.group(1) ?? '';
    final variable = glued.group(2) ?? '';
    if (word.isNotEmpty &&
        variable.isNotEmpty &&
        _gluedProseMathWords.contains(word.toLowerCase())) {
      return <InlineSpan>[
        ..._plainMarkdownToSpans('$word ', base),
        ..._mathSpans(variable, base, display: false),
      ];
    }
  }
  return _mathSpans(tex, base, display: display);
}

/// Wrap bare TeX commands in prose segments that sit outside existing `$…$`.
String _wrapBareTexInProse(String raw) {
  if (!_bareLatexCommandRe.hasMatch(raw)) return raw;
  final buf = StringBuffer();
  var cursor = 0;
  for (final match in _latexChunkRe.allMatches(raw)) {
    if (match.start > cursor) {
      buf.write(_wrapBareCommandsInSegment(raw.substring(cursor, match.start)));
    }
    buf.write(match.group(0));
    cursor = match.end;
  }
  if (cursor < raw.length) {
    buf.write(_wrapBareCommandsInSegment(raw.substring(cursor)));
  }
  return buf.toString();
}

String _wrapBareCommandsInSegment(String segment) {
  if (!_bareLatexCommandRe.hasMatch(segment)) return segment;

  final trimmed = segment.trim();
  if (trimmed.isNotEmpty && _isMostlyBareMathChunk(trimmed)) {
    return segment.replaceFirst(trimmed, '\$${_normalizeTexBody(trimmed)}\$');
  }

  var out = segment;
  // `f(x)=\frac{a}{b}`, lone `\frac{a}{b}`, or `\frac{a}{b}\le -2`.
  out = out.replaceAllMapped(
    RegExp(
      r'(?:[A-Za-z][A-Za-z0-9]*\s*\([^)]*\)\s*=\s*)?'
      r'\\(?:d)?frac\{[^{}]+\}\{[^{}]+\}'
      r'(?:\s*(?:\\(?:le|leq|ge|geq|ne|neq|approx)|[=<>]+)\s*-?\d+(?:\.\d+)?)?',
    ),
    (match) {
      final tex = match.group(0) ?? '';
      if (tex.isEmpty) return tex;
      return '\$$tex\$';
    },
  );
  // `x\neq 2`, `x\le 1`, `x\in\mathbb{R}` left outside `$…$`.
  out = out.replaceAllMapped(
    RegExp(
      r'(?<!\$)((?:[A-Za-z]\s*)?\\(?:ne|neq|le|leq|ge|geq|in|notin)'
      r'\s*(?:-?\d+(?:\.\d+)?|[A-Za-z]|\\(?:mathbb|mathrm|mathbf)\{[^{}]+\}))'
      r'(?!\$)',
    ),
    (match) {
      final tex = (match.group(1) ?? '').trim();
      if (tex.isEmpty) return match.group(0) ?? '';
      return '\$${_normalizeTexBody(tex)}\$';
    },
  );
  return out;
}

/// True when a segment is essentially a formula/option (few prose nouns).
bool _isMostlyBareMathChunk(String trimmed) {
  var probe = trimmed;
  probe = probe.replaceAll(RegExp(r'\\text\{[^{}]*\}'), ' ');
  probe = probe.replaceAll(RegExp(r'\\(?:d)?frac\{[^{}]+\}\{[^{}]+\}'), ' ');
  probe = probe.replaceAll(_bareLatexCommandRe, ' ');
  probe = probe.replaceAll(RegExp(r'\\[{}()]'), ' ');
  probe = probe.replaceAll(RegExp(r'[{}^_\\]'), ' ');
  final proseWords = RegExp(r'[A-Za-zÀ-ÿ]{3,}').allMatches(probe).length;
  return proseWords <= 1;
}

/// Turn `\begin{aligned}...\end{aligned}` (with or without surrounding `$$`)
/// into one or more simple display-math lines flutter_math can render.
String _normalizeAlignedEnvironments(String raw) {
  if (!raw.contains(r'\begin{')) return raw;
  return raw.replaceAllMapped(
    RegExp(
      r'(\$\$\s*)?\\begin\{(aligned\*?|align\*?|eqnarray)\}'
      r'([\s\S]*?)'
      r'\\end\{\2\}(\s*\$\$)?',
    ),
    (match) {
      final body = (match.group(3) ?? '').replaceAll('&', '').trim();
      if (body.isEmpty) return '';
      // Split `\\` rows into separate $$ blocks — more reliable than envs.
      final lines = body
          .split(RegExp(r'\\\\'))
          .map((line) => _normalizeTexBody(line))
          .where((line) => line.isNotEmpty)
          .toList(growable: false);
      if (lines.isEmpty) return '';
      return lines.map((line) => '\$\$$line\$\$').join('\n');
    },
  );
}

/// Wrap remaining bare `\begin{env}...\end{env}` as display math.
String _wrapBareLatexEnvironments(String raw) {
  if (!raw.contains(r'\begin{')) return raw;
  final buffer = StringBuffer();
  var cursor = 0;
  for (final math in _latexChunkRe.allMatches(raw)) {
    if (math.start > cursor) {
      buffer.write(
        _wrapBareLatexEnvironmentsInSegment(raw.substring(cursor, math.start)),
      );
    }
    buffer.write(math.group(0));
    cursor = math.end;
  }
  if (cursor < raw.length) {
    buffer.write(_wrapBareLatexEnvironmentsInSegment(raw.substring(cursor)));
  }
  return buffer.toString();
}

String _wrapBareLatexEnvironmentsInSegment(String segment) {
  return segment.replaceAllMapped(
    RegExp(r'\\begin\{([a-zA-Z*]+)\}([\s\S]*?)\\end\{\1\}'),
    (match) {
      final full = match.group(0) ?? '';
      if (full.isEmpty) return full;
      return '\$\$${_normalizeTexBody(full)}\$\$';
    },
  );
}

/// Drop CMS typos like `Substitusi:$$` without breaking markdown display math.
///
/// Never strip a lone `$$` line — stems use standard:
/// `$$\nf(x)=...\n$$ Nilai $p$`
/// Removing the opener left a dangling `$$` that ate ` Nilai ` and left raw `p$`.
String _cleanupOrphanDisplayDollars(String raw) {
  var out = raw;
  // Orphan opener after a label, before whitespace/EOL: "Substitusi:$$".
  out = out.replaceAllMapped(
    RegExp(r'([A-Za-zÀ-ÿ]+:)\s*\$\$(?=\s|$)'),
    (match) => match.group(1) ?? '',
  );
  // Label glued to the next display formula: "Substitusi:$$p" → newline.
  out = out.replaceAllMapped(
    RegExp(r'([A-Za-zÀ-ÿ]+:)\s*(\$\$)'),
    (match) => '${match.group(1)}\n${match.group(2)}',
  );
  return out.replaceAll(RegExp(r'\n{3,}'), '\n\n');
}

String _normalizeTexBody(String tex) {
  if (tex.isEmpty) return tex;
  var out = tex;
  // Over-escaped commands: `\\div` → `\div` (keep real `\\` line breaks alone).
  out = out.replaceAllMapped(
    RegExp(
      r'\\\\(div|times|cdot|frac|sqrt|pm|mp|le|leq|ge|geq|ne|neq|approx|infty|'
      r'sum|prod|int|alpha|beta|gamma|theta|pi|left|right|overline|underline|'
      r'text|mathrm|mathbf|mathbb|mid|in|notin|begin|end|to|rightarrow|'
      r'leftarrow|quad|qquad|cdotp|ast)\b',
    ),
    (match) => '\\${match.group(1)}',
  );
  // HTML entities that sometimes survive earlier decode inside math.
  out = out
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');
  // flutter_math often fails on `\left\{ \begin{array}{…} … \end{array} \right.`
  // (UTBK quantitative stems). Rewrite to `\begin{cases}…\end{cases}`.
  out = _rewriteLeftBraceArrayToCases(out);
  // Stretched `\left(` / `\right)` trigger RenderResetDimension asserts in
  // flutter_math_fork when nested glyph height < outer delimiter minHeight.
  out = _stripSizingDelimiters(out);
  return out.trim();
}

/// Drop `\left` / `\right` / `\big` sizing — keep the delimiter glyphs only.
String _stripSizingDelimiters(String tex) {
  return tex
      .replaceAll(RegExp(r'\\right\s*\.'), '')
      .replaceAll(RegExp(r'\\left\s*\.'), '')
      .replaceAll(RegExp(r'\\(?:big|Big|bigg|Bigg)[lrm]?\s*'), '')
      .replaceAll(RegExp(r'\\left\s*'), '')
      .replaceAll(RegExp(r'\\right\s*'), '');
}

/// `\left\{ \begin{array}{rcrcr} ax & + & y & = & 6 \\ … \end{array} \right.`
/// → `\begin{cases} ax + y = 6 \\ … \end{cases}`
String _rewriteLeftBraceArrayToCases(String tex) {
  return tex.replaceAllMapped(
    RegExp(
      r'\\left\s*\\\{\s*'
      r'\\begin\{array\}\{[lcr|]+\}'
      r'([\s\S]*?)'
      r'\\end\{array\}\s*'
      // `\right.` — trailing `.` must be a literal period (`\.`), not `\\.`
      r'\\right\s*\.',
    ),
    (match) {
      final body = match.group(1) ?? '';
      final rows = body
          .split(RegExp(r'\\\\'))
          .map((row) {
            return row
                .replaceAll('&', ' ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim();
          })
          .where((row) => row.isNotEmpty)
          .join(r' \\ ');
      if (rows.isEmpty) return match.group(0)!;
      return '\\begin{cases}$rows\\end{cases}';
    },
  );
}

/// Math as WidgetSpan carrier — [QuestionRichContent] lifts children into a
/// [Wrap] so flutter_math never lays out inside Text (avoids RenderShiftBaseline).
List<InlineSpan> _mathSpans(
  String tex,
  TextStyle? base, {
  required bool display,
}) {
  final fontSize = (base?.fontSize ?? 16)
      .roundToDouble()
      .clamp(12.0, 28.0)
      .toDouble();
  final style = (base ?? const TextStyle()).copyWith(
    inherit: false,
    color: base?.color ?? const Color(0xFF111827),
    fontSize: fontSize,
    height: 1.0,
    fontStyle: FontStyle.normal,
    decoration: TextDecoration.none,
    decorationColor: const Color(0x00000000),
  );
  final fallbackStyle = style.copyWith(
    fontStyle: FontStyle.italic,
    height: display ? 1.35 : 1.2,
  );
  final chunks = _splitTexForWrap(tex);
  final spans = <InlineSpan>[];
  if (display) {
    spans.add(TextSpan(text: '\n', style: style));
  }
  for (var i = 0; i < chunks.length; i++) {
    final chunk = chunks[i];
    if (chunk.isEmpty) continue;
    if (i > 0) {
      spans.add(TextSpan(text: ' ', style: style));
    }
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: _SafeMathTex(
          tex: chunk,
          display: display,
          style: style,
          fallbackStyle: fallbackStyle,
        ),
      ),
    );
  }
  if (display) {
    spans.add(TextSpan(text: '\n', style: style));
  }
  return spans;
}

/// Lift WidgetSpan math out of [Text.rich] into [Wrap] / block rows.
Widget _spansToWidgets(
  List<InlineSpan> spans,
  TextStyle? base, {
  required double maxWidth,
}) {
  final hasWidget = spans.any(_spanTreeHasWidget);
  if (!hasWidget) {
    return Text.rich(
      TextSpan(style: base, children: spans),
      textAlign: TextAlign.left,
      softWrap: true,
      overflow: TextOverflow.visible,
    );
  }

  final rows = <Widget>[];
  var inline = <Widget>[];

  void flushInline() {
    if (inline.isEmpty) return;
    rows.add(
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        runSpacing: 4,
        children: List<Widget>.of(inline),
      ),
    );
    inline = <Widget>[];
  }

  void addText(String text, TextStyle? style) {
    if (text.isEmpty) return;
    final resolvedStyle = style ?? base;
    // Hard line breaks from display-math wrappers → new rows.
    final parts = text.split('\n');
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      if (part.isNotEmpty) {
        final trimmed = part.trim();
        final startsWithPunct =
            inline.isNotEmpty && RegExp(r'^[,.;:!?)\]]').hasMatch(trimmed);
        if (trimmed.isNotEmpty && trimmed.length <= 24 && !startsWithPunct) {
          inline.add(Text(trimmed, style: resolvedStyle));
        } else {
          // Split long prose into word tokens so inline math sits smoothly
          // inside Wrap instead of forcing full-width line breaks.
          final tokens = trimmed
              .split(RegExp(r'\s+'))
              .where((t) => t.isNotEmpty)
              .toList();
          for (var j = 0; j < tokens.length; j++) {
            final token = tokens[j];
            // Attach leading punctuation (e.g. `,`, `.`, `)`) to the preceding
            // inline math widget so it never orphans onto a new line.
            final isLeadingPunct =
                j == 0 &&
                inline.isNotEmpty &&
                RegExp(r'^[,.;:!?)\]]+$').hasMatch(token);
            if (isLeadingPunct) {
              final prev = inline.removeLast();
              inline.add(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    prev,
                    Text(token, style: resolvedStyle),
                  ],
                ),
              );
            } else {
              inline.add(Text(token, style: resolvedStyle));
            }
          }
        }
      }
      if (i < parts.length - 1) {
        flushInline();
      }
    }
  }

  void walk(InlineSpan span, TextStyle? inherited) {
    if (span is WidgetSpan) {
      final child = span.child;
      final isDisplayMath = child is _SafeMathTex && child.display;
      if (isDisplayMath) {
        flushInline();
        rows.add(
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: child,
          ),
        );
      } else {
        inline.add(child);
      }
      return;
    }
    if (span is TextSpan) {
      final style = span.style ?? inherited ?? base;
      final text = span.text;
      if (text != null && text.isNotEmpty) {
        addText(text, style);
      }
      final children = span.children;
      if (children != null) {
        for (final child in children) {
          walk(child, style);
        }
      }
    }
  }

  for (final span in spans) {
    walk(span, base);
  }
  flushInline();

  if (rows.isEmpty) return const SizedBox.shrink();
  if (rows.length == 1) return rows.first;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: rows,
  );
}

bool _spanTreeHasWidget(InlineSpan span) {
  if (span is WidgetSpan) return true;
  if (span is TextSpan) {
    final children = span.children;
    if (children != null) {
      return children.any(_spanTreeHasWidget);
    }
  }
  return false;
}

class _SafeMathTex extends StatefulWidget {
  const _SafeMathTex({
    required this.tex,
    required this.display,
    required this.style,
    required this.fallbackStyle,
  });

  final String tex;
  final bool display;
  final TextStyle style;
  final TextStyle fallbackStyle;

  @override
  State<_SafeMathTex> createState() => _SafeMathTexState();
}

class _SafeMathTexState extends State<_SafeMathTex> {
  bool _usePlain = false;

  @override
  Widget build(BuildContext context) {
    final plain = Text(
      _texToPlainFallback(widget.tex),
      style: widget.fallbackStyle,
      softWrap: true,
    );
    if (_usePlain) return plain;

    final maxWidth = MediaQuery.sizeOf(context).width * 0.92;
    final fontSize = (widget.style.fontSize ?? 16).ceilToDouble().clamp(
      14.0,
      28.0,
    );
    final mathStyle = widget.style.copyWith(fontSize: fontSize, height: 1.0);
    // Already normalized upstream; strip again for direct/chunked paths.
    final tex = _stripSizingDelimiters(widget.tex);

    Widget math;
    try {
      math = Math.tex(
        tex,
        mathStyle: widget.display ? MathStyle.display : MathStyle.text,
        textStyle: mathStyle,
        onErrorFallback: (_) => plain,
      );
    } catch (_) {
      return plain;
    }

    return _MathLayoutGuard(
      maxWidth: maxWidth,
      onLayoutFailed: () {
        if (!mounted || _usePlain) return;
        setState(() => _usePlain = true);
      },
      child: math,
    );
  }
}

/// Loosens vertical min constraints around [child] and falls back if layout
/// still asserts (flutter_math_fork delimiter bugs).
class _MathLayoutGuard extends SingleChildRenderObjectWidget {
  const _MathLayoutGuard({
    required this.maxWidth,
    required this.onLayoutFailed,
    required Widget child,
  }) : super(child: child);

  final double maxWidth;
  final VoidCallback onLayoutFailed;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderMathLayoutGuard(
      maxWidth: maxWidth,
      onLayoutFailed: onLayoutFailed,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderMathLayoutGuard renderObject,
  ) {
    renderObject
      ..maxWidth = maxWidth
      ..onLayoutFailed = onLayoutFailed;
  }
}

class _RenderMathLayoutGuard extends RenderProxyBox {
  _RenderMathLayoutGuard({
    required double maxWidth,
    required this.onLayoutFailed,
  }) : _maxWidth = maxWidth;

  double _maxWidth;
  VoidCallback onLayoutFailed;
  bool _reportedFailure = false;

  set maxWidth(double value) {
    if (_maxWidth == value) return;
    _maxWidth = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }

    final loose = BoxConstraints(
      minWidth: 0,
      maxWidth: _maxWidth.isFinite
          ? _maxWidth
          : (constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : double.infinity),
      minHeight: 0,
      maxHeight: constraints.hasBoundedHeight
          ? constraints.maxHeight
          : double.infinity,
    );

    try {
      child.layout(loose, parentUsesSize: true);
      size = constraints.constrain(child.size);
    } catch (_) {
      // Nested KaTeX delimiter assert — size to zero this frame, swap to plain.
      size = constraints.constrain(Size.zero);
      if (!_reportedFailure) {
        _reportedFailure = true;
        scheduleMicrotask(onLayoutFailed);
      }
    }
  }
}

/// Break points so long equations wrap downward at full font size.
List<String> _splitTexForWrap(String tex) {
  final trimmed = tex.trim();
  if (trimmed.isEmpty) return const <String>[];
  // Keep `\frac` / `\dfrac` in one Math widget — splitting at `=` breaks them.
  if (RegExp(r'\\(?:d)?frac\b').hasMatch(trimmed)) {
    return <String>[trimmed];
  }
  final re = RegExp(r'(\\times|\\div|\\cdot|\\pm|=)');
  final matches = re.allMatches(trimmed).toList(growable: false);
  if (matches.isEmpty) return <String>[trimmed];

  final chunks = <String>[];
  final head = trimmed.substring(0, matches.first.start).trim();
  if (head.isNotEmpty) chunks.add(head);
  for (var i = 0; i < matches.length; i++) {
    final start = matches[i].start;
    final end = i + 1 < matches.length ? matches[i + 1].start : trimmed.length;
    final chunk = trimmed.substring(start, end).trim();
    if (chunk.isNotEmpty) chunks.add(chunk);
  }
  return chunks.isEmpty ? <String>[trimmed] : chunks;
}

String _texToPlainFallback(String tex) {
  final out = _rewriteLeftBraceArrayToCases(tex);
  return out
      .replaceAll(RegExp(r'\\begin\{[a-zA-Z*]+\}'), '')
      .replaceAll(RegExp(r'\\end\{[a-zA-Z*]+\}'), '')
      // Stray array column specs if begin{array} was stripped first.
      .replaceAll(RegExp(r'\{[lcr|]+\}'), '')
      .replaceAll('&', '')
      .replaceAll(r'\div', '÷')
      .replaceAll(r'\times', '×')
      .replaceAll(r'\cdot', '·')
      .replaceAll(r'\pm', '±')
      .replaceAll(r'\mp', '∓')
      .replaceAll(r'\rightarrow', '→')
      .replaceAll(r'\leftarrow', '←')
      .replaceAll(r'\notin', '∉')
      .replaceAll(r'\infty', '∞')
      .replaceAll(r'\approx', '≈')
      .replaceAll(r'\neq', '≠')
      .replaceAll(r'\leq', '≤')
      .replaceAll(r'\geq', '≥')
      .replaceAll(RegExp(r'\\le\b'), '≤')
      .replaceAll(RegExp(r'\\ge\b'), '≥')
      .replaceAll(RegExp(r'\\ne\b'), '≠')
      .replaceAll(RegExp(r'\\in\b'), '∈')
      .replaceAll(RegExp(r'\\mid\b'), '|')
      .replaceAll(RegExp(r'\\left\b'), '')
      .replaceAll(RegExp(r'\\right\b'), '')
      .replaceAll(r'\,', ' ')
      .replaceAll(r'\;', ' ')
      .replaceAll(r'\!', '')
      .replaceAll(r'\quad', '  ')
      .replaceAll(r'\qquad', '   ')
      .replaceAllMapped(
        RegExp(r'\\(?:d)?frac\{([^{}]+)\}\{([^{}]+)\}'),
        (m) => '(${m.group(1)})/(${m.group(2)})',
      )
      .replaceAll(r'\\', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Web `QuizMarkdownContent` prep before remark emphasis.
///
/// Jammed empty markers are spacers, not bold: `****` and `** **` become a
/// space. `*600c****m****3*` is therefore `*600c m 3*` (one italic run).
String _normalizeWebEmphasis(String input) {
  if (!input.contains('*')) return input;
  var out = input.replaceAll(RegExp(r'\*\*\s*\*\*'), ' ');
  out = out.replaceAll(RegExp(r'(?<!\*)\*\s+\*(?!\*)'), ' ');
  return out;
}

/// Unescape common Markdown backslash-escaped punctuation (e.g. `1\)`, `1\.`,
/// `\-`, `\*`) that CMS/Notion/Markdown exports emit outside LaTeX math.
String _unescapeMarkdownPunctuation(String input) {
  if (!input.contains(r'\')) return input;
  return input.replaceAllMapped(
    RegExp(r'\\([()\[\].\-*_+#!])'),
    (match) => match.group(1)!,
  );
}

List<InlineSpan> _plainMarkdownToSpans(String raw, TextStyle? base) {
  if (raw.isEmpty) return const <InlineSpan>[];
  final normalized = _normalizeWebEmphasis(raw);
  if (!normalized.contains('*') && !normalized.contains('_')) {
    return <InlineSpan>[
      TextSpan(text: _unescapeMarkdownPunctuation(normalized), style: base),
    ];
  }

  final spans = <InlineSpan>[];
  // Allow optional spaces inside markers: ** bold **, * italic *
  final pattern = RegExp(
    r'(\*\*\s*(.+?)\s*\*\*)|(\*(?!\s)(.+?)\*)|(__\s*(.+?)\s*__)|(_(?!\s)(.+?)_)',
    dotAll: true,
  );
  var cursor = 0;
  for (final match in pattern.allMatches(normalized)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(
          text: _unescapeMarkdownPunctuation(
            normalized.substring(cursor, match.start),
          ),
          style: base,
        ),
      );
    }
    final isBold = match.group(1) != null || match.group(5) != null;
    final isItalic = match.group(3) != null || match.group(7) != null;
    final inner = _unescapeMarkdownPunctuation(
      match.group(2) ??
          match.group(4) ??
          match.group(6) ??
          match.group(8) ??
          '',
    );
    spans.add(
      TextSpan(
        text: inner,
        style: (base ?? const TextStyle()).copyWith(
          fontWeight: isBold ? FontWeight.w700 : base?.fontWeight,
          fontStyle: isItalic ? FontStyle.italic : base?.fontStyle,
        ),
      ),
    );
    cursor = match.end;
  }
  if (cursor < normalized.length) {
    spans.add(
      TextSpan(
        text: _unescapeMarkdownPunctuation(normalized.substring(cursor)),
        style: base,
      ),
    );
  }
  return spans.isEmpty
      ? <InlineSpan>[
          TextSpan(text: _unescapeMarkdownPunctuation(normalized), style: base),
        ]
      : spans;
}

/// Public helper for inline quiz text (e.g. annotation_combine segments).
List<InlineSpan> responseTextSpans(String raw, {TextStyle? style}) {
  return _htmlToSpans(raw, style);
}

/// Exposed for regression tests covering malformed CMS math payloads.
String prepareResponseLatexSource(String raw) => _prepareLatexSource(raw);

bool _needsRichParse(String raw) {
  // Tags, entities, TeX, or markdown `*emphasis*`.
  // Plain `_` blanks (____) stay on the fast path so they are not eaten as italic.
  return raw.contains('<') ||
      raw.contains('&') ||
      raw.contains(r'$') ||
      raw.contains(r'\') ||
      raw.contains('*');
}

/// Extracts common image URL forms from question and answer payloads.
/// Host applications can pass resolved [QuestionRichContent.imageUrls] when
/// their CMS requires custom relative-path or CDN rules.
List<String> extractQuestionImageUrls(Object? value) {
  final urls = <String>[];
  final seen = <String>{};
  final imagePattern = RegExp(
    r'''(?:<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["']|!\[[^\]]*\]\(([^)\s]+)|https?://[^\s"'<>]+\.(?:avif|bmp|gif|jpe?g|png|webp)(?:[?#][^\s"'<>]*)?)''',
    caseSensitive: false,
  );
  void visit(Object? item, {bool imageContext = false}) {
    if (item is String) {
      for (final match in imagePattern.allMatches(item)) {
        final url = match.group(1) ?? match.group(2) ?? match.group(3);
        if (url != null && url.isNotEmpty && seen.add(url)) urls.add(url);
      }
      final trimmed = item.trim();
      if (imageContext &&
          (trimmed.startsWith('https://') || trimmed.startsWith('http://')) &&
          seen.add(trimmed)) {
        urls.add(trimmed);
      }
    } else if (item is List) {
      for (final child in item) {
        visit(child, imageContext: imageContext);
      }
    } else if (item is Map) {
      final type = item['type']?.toString().toLowerCase() ?? '';
      final mime =
          (item['mime_type'] ?? item['mimeType'])?.toString().toLowerCase() ??
          '';
      final isImage =
          imageContext || type == 'image' || mime.startsWith('image/');
      for (final entry in item.entries) {
        final key = entry.key.toString().toLowerCase();
        visit(
          entry.value,
          imageContext:
              isImage || key.contains('image') || key.contains('photo'),
        );
      }
    }
  }

  visit(value);
  return urls;
}
