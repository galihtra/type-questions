import 'package:flutter/material.dart';

import 'question_models.dart';

typedef QuestionMatchingCardBuilder =
    Widget Function(
      BuildContext context,
      String id,
      String text,
      bool left,
      QuestionMatchingStatus status,
      VoidCallback? onTap,
    );

typedef QuestionMatchingDotBuilder =
    Widget Function(
      BuildContext context,
      String id,
      bool left,
      QuestionMatchingStatus status,
      Key key,
      VoidCallback? onTap,
    );

/// Pair-matching input. The host owns scoring and persistence.
class QuestionMatchingInput extends StatefulWidget {
  const QuestionMatchingInput({
    required this.pairs,
    required this.selected,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.reviewMode = false,
    this.shuffleSeed = 0,
    this.style = const QuestionInputStyle(),
    this.cardBuilder,
    this.dotBuilder,
    this.gutterWidth = 72,
    this.rowSpacing = 16,
    this.lineWidth = 3.5,
    this.idleLineColor,
    this.correctLineColor,
    this.incorrectLineColor,
  });

  final List<QuestionMatchingPair> pairs;
  final Map<String, String> selected;
  final bool enabled;
  final ValueChanged<Map<String, String>> onChanged;
  final bool reviewMode;
  final int shuffleSeed;
  final QuestionInputStyle style;
  final QuestionMatchingCardBuilder? cardBuilder;
  final QuestionMatchingDotBuilder? dotBuilder;
  final double gutterWidth;
  final double rowSpacing;
  final double lineWidth;
  final Color? idleLineColor;
  final Color? correctLineColor;
  final Color? incorrectLineColor;

  @override
  State<QuestionMatchingInput> createState() => _QuestionMatchingInputState();
}

class _QuestionMatchingInputState extends State<QuestionMatchingInput> {
  String? _left;
  String? _right;
  final _stackKey = GlobalKey();
  final _leftKeys = <String, GlobalKey>{};
  final _rightKeys = <String, GlobalKey>{};
  List<_MatchingLine> _lines = const [];

  List<QuestionMatchingPair> get _rightItems {
    final items = [...widget.pairs];
    if (items.length <= 1) return items;
    final shuffled = [...items];
    for (var n = shuffled.length - 1; n > 0; n--) {
      final swap = (n * 7 + widget.shuffleSeed + 3) % (n + 1);
      final tmp = shuffled[n];
      shuffled[n] = shuffled[swap];
      shuffled[swap] = tmp;
    }
    final identity = [
      for (var i = 0; i < shuffled.length; i++) shuffled[i].id == items[i].id,
    ].every((item) => item);
    if (identity && shuffled.length > 1) {
      final tmp = shuffled[0];
      shuffled[0] = shuffled[1];
      shuffled[1] = tmp;
    }
    return shuffled;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  void didUpdateWidget(covariant QuestionMatchingInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  @override
  Widget build(BuildContext context) {
    final rightItems = _rightItems;
    return Stack(
      key: _stackKey,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _MatchingLinesPainter(_lines, widget.lineWidth),
          ),
        ),
        Column(
          children: [
            for (var i = 0; i < widget.pairs.length; i++) ...[
              _row(
                widget.pairs[i],
                i < rightItems.length ? rightItems[i] : null,
              ),
              if (i != widget.pairs.length - 1)
                SizedBox(height: widget.rowSpacing),
            ],
          ],
        ),
      ],
    );
  }

  Widget _row(QuestionMatchingPair left, QuestionMatchingPair? right) {
    _leftKeys.putIfAbsent(left.id, GlobalKey.new);
    if (right != null) _rightKeys.putIfAbsent(right.id, GlobalKey.new);
    return Row(
      children: [
        Expanded(child: _card(left.id, left.left, true)),
        SizedBox(
          width: widget.gutterWidth,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _dot(left.id, true),
              if (right != null) _dot(right.id, false),
            ],
          ),
        ),
        Expanded(
          child: right == null
              ? const SizedBox.shrink()
              : _card(right.id, right.right, false),
        ),
      ],
    );
  }

  Widget _card(String id, String text, bool left) {
    final status = left ? _leftStatus(id) : _rightStatus(id);
    final onTap = widget.enabled && !widget.reviewMode
        ? () => left ? _tapLeft(id) : _tapRight(id)
        : null;
    if (widget.cardBuilder != null) {
      return widget.cardBuilder!(context, id, text, left, status, onTap);
    }
    final colors = _cardColors(status);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.$1,
          borderRadius: BorderRadius.circular(widget.style.radius),
          border: Border.all(color: colors.$2, width: 2),
        ),
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style:
              widget.style.contentTextStyle?.copyWith(color: colors.$3) ??
              TextStyle(color: colors.$3, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _dot(String id, bool left) {
    final status = left ? _leftStatus(id) : _rightStatus(id);
    final key = left ? _leftKeys[id]! : _rightKeys[id]!;
    final onTap = widget.enabled && !widget.reviewMode
        ? () => left ? _tapLeft(id) : _tapRight(id)
        : null;
    if (widget.dotBuilder != null) {
      return widget.dotBuilder!(context, id, left, status, key, onTap);
    }
    final color = switch (status) {
      QuestionMatchingStatus.active =>
        widget.style.selectedColor ?? Theme.of(context).colorScheme.primary,
      QuestionMatchingStatus.correct =>
        widget.style.correctColor ?? Colors.green,
      QuestionMatchingStatus.incorrect =>
        widget.style.incorrectColor ?? Theme.of(context).colorScheme.error,
      _ => widget.style.borderColor ?? const Color(0xFF45A800),
    };
    return GestureDetector(
      onTap: onTap,
      child: Container(
        key: key,
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          border: Border.all(color: color, width: 4),
        ),
      ),
    );
  }

  QuestionMatchingStatus _leftStatus(String id) {
    final connected = widget.selected.containsKey(id);
    if (widget.reviewMode) {
      if (!connected) return QuestionMatchingStatus.incorrect;
      return widget.selected[id] == id
          ? QuestionMatchingStatus.correct
          : QuestionMatchingStatus.incorrect;
    }
    if (_left == id) return QuestionMatchingStatus.active;
    if (connected) return QuestionMatchingStatus.connected;
    return QuestionMatchingStatus.idle;
  }

  QuestionMatchingStatus _rightStatus(String id) {
    final leftId = widget.selected.entries
        .where((item) => item.value == id)
        .map((item) => item.key)
        .firstOrNull;
    if (widget.reviewMode) {
      if (leftId == null) return QuestionMatchingStatus.incorrect;
      return leftId == id
          ? QuestionMatchingStatus.correct
          : QuestionMatchingStatus.incorrect;
    }
    if (_right == id) return QuestionMatchingStatus.active;
    if (leftId != null) return QuestionMatchingStatus.connected;
    return QuestionMatchingStatus.idle;
  }

  (Color, Color, Color) _cardColors(QuestionMatchingStatus status) =>
      switch (status) {
        QuestionMatchingStatus.active => (
          (widget.style.selectedColor ?? Colors.lightBlue).withValues(
            alpha: .12,
          ),
          widget.style.selectedColor ?? Colors.lightBlue,
          widget.style.textColor ?? Colors.black87,
        ),
        QuestionMatchingStatus.connected => (
          widget.style.backgroundColor ?? Colors.white,
          widget.style.borderColor ?? Colors.blueGrey.shade100,
          widget.style.textColor ?? Colors.black87,
        ),
        QuestionMatchingStatus.correct => (
          widget.style.correctBackgroundColor ?? Colors.green.shade50,
          widget.style.correctColor ?? Colors.green,
          widget.style.correctColor ?? Colors.green.shade800,
        ),
        QuestionMatchingStatus.incorrect => (
          widget.style.incorrectBackgroundColor ?? Colors.red.shade50,
          widget.style.incorrectColor ?? Colors.red,
          widget.style.incorrectColor ?? Colors.red.shade800,
        ),
        QuestionMatchingStatus.idle => (
          widget.style.backgroundColor ?? Colors.white,
          widget.style.borderColor ?? Colors.blueGrey.shade100,
          widget.style.textColor ?? Colors.black87,
        ),
      };

  void _tapLeft(String id) {
    if (widget.selected.containsKey(id) && _right == null) {
      final next = {...widget.selected}..remove(id);
      widget.onChanged(next);
      setState(() => _left = id);
      return;
    }
    if (_right != null) {
      _connect(id, _right!);
      return;
    }
    setState(() => _left = _left == id ? null : id);
  }

  void _tapRight(String id) {
    final existing = widget.selected.entries
        .where((item) => item.value == id)
        .map((item) => item.key)
        .firstOrNull;
    if (existing != null && _left == null) {
      final next = {...widget.selected}..remove(existing);
      widget.onChanged(next);
      setState(() => _right = id);
      return;
    }
    if (_left != null) {
      _connect(_left!, id);
      return;
    }
    setState(() => _right = _right == id ? null : id);
  }

  void _connect(String left, String right) {
    final next = {...widget.selected}
      ..removeWhere((key, value) => value == right);
    next[left] = right;
    widget.onChanged(next);
    setState(() {
      _left = null;
      _right = null;
    });
  }

  void _measure() {
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || !stack.hasSize) return;
    final origin = stack.localToGlobal(Offset.zero);
    final lines = <_MatchingLine>[];
    widget.selected.forEach((left, right) {
      final leftBox =
          _leftKeys[left]?.currentContext?.findRenderObject() as RenderBox?;
      final rightBox =
          _rightKeys[right]?.currentContext?.findRenderObject() as RenderBox?;
      if (leftBox == null || rightBox == null) return;
      final start =
          leftBox.localToGlobal(leftBox.size.center(Offset.zero)) - origin;
      final end =
          rightBox.localToGlobal(rightBox.size.center(Offset.zero)) - origin;
      final color = !widget.reviewMode
          ? (widget.idleLineColor ?? const Color(0xFFA8B5C7))
          : left == right
          ? (widget.correctLineColor ??
                widget.style.correctColor ??
                const Color(0xFF22C55E))
          : (widget.incorrectLineColor ??
                widget.style.incorrectColor ??
                const Color(0xFFEF4444));
      lines.add(_MatchingLine(start: start, end: end, color: color));
    });
    if (!mounted) return;
    if (_sameLines(_lines, lines)) return;
    setState(() => _lines = lines);
  }

  bool _sameLines(List<_MatchingLine> left, List<_MatchingLine> right) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i].start != right[i].start ||
          left[i].end != right[i].end ||
          left[i].color != right[i].color) {
        return false;
      }
    }
    return true;
  }
}

class _MatchingLine {
  const _MatchingLine({
    required this.start,
    required this.end,
    required this.color,
  });

  final Offset start;
  final Offset end;
  final Color color;
}

class _MatchingLinesPainter extends CustomPainter {
  const _MatchingLinesPainter(this.lines, this.strokeWidth);

  final List<_MatchingLine> lines;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in lines) {
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(line.start, line.end, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MatchingLinesPainter oldDelegate) =>
      oldDelegate.lines != lines || oldDelegate.strokeWidth != strokeWidth;
}
