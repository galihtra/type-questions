import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'question_inputs.dart';
import 'question_models.dart';
import 'question_rich_content.dart';

/// Weighted single-choice input (MCQ score / partial-credit choice).
class QuestionScoreChoiceInput extends StatelessWidget {
  const QuestionScoreChoiceInput({
    required this.options,
    required this.selectedKey,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.reviewMode = false,
    this.correctKeys = const <String>{},
    this.optionScores = const <String, int>{},
    this.style = const QuestionInputStyle(),
  });

  final List<QuestionOption> options;
  final String? selectedKey;
  final bool enabled;
  final ValueChanged<String?> onChanged;
  final bool reviewMode;
  final Set<String> correctKeys;
  final Map<String, int> optionScores;
  final QuestionInputStyle style;

  @override
  Widget build(BuildContext context) => QuestionChoiceInput(
    options: options,
    selectedKeys: <String>{if (selectedKey != null) selectedKey!},
    enabled: enabled,
    onChanged: (key) => onChanged(key),
    reviewMode: reviewMode,
    correctKeys: correctKeys,
    style: style,
    tileBuilder: (context, option, state, selected, canChange, onTap) {
      final color = switch (state) {
        QuestionAnswerState.correct =>
          style.correctColor ?? Colors.green.shade700,
        QuestionAnswerState.incorrect =>
          style.incorrectColor ?? Theme.of(context).colorScheme.error,
        QuestionAnswerState.selected =>
          style.selectedColor ?? Theme.of(context).colorScheme.primary,
        _ => style.borderColor ?? Theme.of(context).colorScheme.outlineVariant,
      };
      final score = optionScores[option.key] ?? option.score;
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: canChange ? onTap : null,
          borderRadius: BorderRadius.circular(style.radius),
          child: Ink(
            padding: style.padding,
            decoration: BoxDecoration(
              color: _choiceBackground(context, style, state),
              borderRadius: BorderRadius.circular(style.radius),
              border: Border.all(color: color),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: QuestionRichContent(
                    value: option.content ?? option.label,
                    text: option.label,
                    imageUrls: option.imageUrls,
                    textStyle: style.contentTextStyle,
                  ),
                ),
                if (reviewMode && score != null) ...<Widget>[
                  const SizedBox(width: 8),
                  Text(
                    selected
                        ? (correctKeys.contains(option.key)
                              ? 'Benar · $score'
                              : 'Skor $score')
                        : 'Skor $score',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Writing input with optional sample answer and score feedback.
class QuestionWritingInput extends StatelessWidget {
  const QuestionWritingInput({
    required this.value,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.prompt,
    this.promptContent,
    this.promptImageUrls,
    this.sampleAnswer,
    this.review,
    this.minLines = 6,
    this.maxLines = 12,
    this.hintText = 'Write your answer',
    this.style = const QuestionInputStyle(),
  });

  final String? prompt;
  final Object? promptContent;
  final List<String>? promptImageUrls;
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final String? sampleAnswer;
  final QuestionWritingReviewData? review;
  final int minLines;
  final int maxLines;
  final String hintText;
  final QuestionInputStyle style;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if ((prompt?.trim().isNotEmpty ?? false) ||
          promptContent != null) ...<Widget>[
        QuestionRichContent(
          value: promptContent ?? prompt,
          text: prompt,
          imageUrls: promptImageUrls,
          textStyle: style.contentTextStyle,
        ),
        const SizedBox(height: 16),
      ],
      if (review == null)
        TextFormField(
          initialValue: value,
          enabled: enabled,
          minLines: minLines,
          maxLines: maxLines,
          onChanged: onChanged,
          textAlignVertical: TextAlignVertical.top,
          decoration: InputDecoration(
            hintText: hintText,
            alignLabelWithHint: true,
            filled: true,
            contentPadding: style.padding,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(style.radius),
            ),
          ),
        )
      else ...<Widget>[
        _WritingCard(
          title: 'Your answer',
          child: Text(value.isEmpty ? '—' : value),
        ),
        if ((sampleAnswer?.trim().isNotEmpty ?? false)) ...<Widget>[
          const SizedBox(height: 10),
          _WritingCard(title: 'Sample answer', child: Text(sampleAnswer!)),
        ],
        const SizedBox(height: 10),
        _WritingCard(
          title: review!.verdict ?? 'Review',
          child: Wrap(
            spacing: 16,
            runSpacing: 8,
            children: <Widget>[
              if (review!.similarity != null)
                Text('Similarity ${review!.similarity}%'),
              if (review!.keywordMatched != null &&
                  review!.keywordTotal != null)
                Text(
                  'Keywords ${review!.keywordMatched}/${review!.keywordTotal}',
                ),
            ],
          ),
        ),
      ],
    ],
  );
}

@immutable
class QuestionWritingReviewData {
  const QuestionWritingReviewData({
    this.similarity,
    this.keywordMatched,
    this.keywordTotal,
    this.verdict,
  });
  final int? similarity;
  final int? keywordMatched;
  final int? keywordTotal;
  final String? verdict;
}

class _WritingCard extends StatelessWidget {
  const _WritingCard({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
}

typedef QuestionArrangingChipBuilder =
    Widget Function(
      BuildContext context,
      QuestionOption option,
      bool selected,
      bool enabled,
      VoidCallback? onTap,
    );

/// Word ordering input used by arranging-word questions.
class QuestionArrangingWordInput extends StatelessWidget {
  const QuestionArrangingWordInput({
    required this.options,
    required this.selectedKeys,
    required this.enabled,
    required this.onAdd,
    required this.onRemoveAt,
    super.key,
    this.prompt,
    this.promptContent,
    this.promptImageUrls,
    this.style = const QuestionInputStyle(),
    this.showHint = true,
    this.hintText = 'Tap words to build the answer',
    this.emptyAnswerText = 'Your answer will appear here.',
    this.answerArea,
    this.chipBuilder,
    this.bankAlignment = WrapAlignment.start,
    this.showUsedBankItems = false,
  });

  final List<QuestionOption> options;
  final List<String> selectedKeys;
  final bool enabled;
  final ValueChanged<String> onAdd;
  final ValueChanged<int> onRemoveAt;
  final String? prompt;
  final Object? promptContent;
  final List<String>? promptImageUrls;
  final QuestionInputStyle style;
  final bool showHint;
  final String hintText;
  final String emptyAnswerText;
  final Widget? answerArea;
  final QuestionArrangingChipBuilder? chipBuilder;
  final WrapAlignment bankAlignment;
  final bool showUsedBankItems;

  @override
  Widget build(BuildContext context) {
    final byKey = <String, QuestionOption>{
      for (final option in options) option.key: option,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if ((prompt?.trim().isNotEmpty ?? false) ||
            promptContent != null) ...<Widget>[
          QuestionRichContent(
            value: promptContent ?? prompt,
            text: prompt,
            imageUrls: promptImageUrls,
          ),
          const SizedBox(height: 14),
        ],
        if (showHint) ...<Widget>[
          Text(hintText, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
        ],
        answerArea ??
            Container(
              constraints: const BoxConstraints(minHeight: 68),
              padding: style.padding,
              decoration: BoxDecoration(
                border: Border.all(
                  color:
                      style.borderColor ??
                      Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(style.radius),
              ),
              child: selectedKeys.isEmpty
                  ? Text(emptyAnswerText)
                  : Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: <Widget>[
                        for (
                          var index = 0;
                          index < selectedKeys.length;
                          index++
                        )
                          _selectedChip(
                            context,
                            byKey[selectedKeys[index]] ??
                                QuestionOption(
                                  key: selectedKeys[index],
                                  label: selectedKeys[index],
                                ),
                            index,
                          ),
                      ],
                    ),
            ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: bankAlignment,
          children: <Widget>[
            for (final option in options)
              if (showUsedBankItems || !_isUsed(option.key))
                chipBuilder?.call(
                      context,
                      option,
                      _isUsed(option.key),
                      enabled && !_isUsed(option.key),
                      enabled && !_isUsed(option.key)
                          ? () => onAdd(option.key)
                          : null,
                    ) ??
                    _RichContentChip(
                      tappable: true,
                      side: style.borderColor,
                      backgroundColor: style.backgroundColor,
                      label: QuestionRichContent(
                        value: option.content ?? option.label,
                        text: option.label,
                        imageUrls: option.imageUrls,
                        textStyle: style.contentTextStyle,
                        imageHeight: 70,
                        shrinkWrap: true,
                      ),
                      onPressed: enabled && !_isUsed(option.key)
                          ? () => onAdd(option.key)
                          : null,
                    ),
          ],
        ),
      ],
    );
  }

  bool _isUsed(String key) => selectedKeys.contains(key);

  Widget _selectedChip(BuildContext context, QuestionOption option, int index) {
    return chipBuilder?.call(
          context,
          option,
          true,
          enabled,
          enabled ? () => onRemoveAt(index) : null,
        ) ??
        InputChip(
          label: Text(option.label),
          onDeleted: enabled ? () => onRemoveAt(index) : null,
        );
  }
}

/// Chip-shaped container for [QuestionRichContent]. Material chips size
/// their label with a dry layout, which math content does not measure
/// reliably.
class _RichContentChip extends StatelessWidget {
  const _RichContentChip({
    required this.label,
    this.tappable = false,
    this.onPressed,
    this.side,
    this.backgroundColor,
  });

  final Widget label;
  final bool tappable;
  final VoidCallback? onPressed;
  final Color? side;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disabled = tappable && onPressed == null;
    Widget chip = Material(
      color: backgroundColor ?? theme.colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: side ?? theme.colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: DefaultTextStyle.merge(
            style: theme.textTheme.labelLarge,
            child: label,
          ),
        ),
      ),
    );
    if (disabled) chip = Opacity(opacity: 0.38, child: chip);
    return tappable
        ? Semantics(button: true, enabled: !disabled, child: chip)
        : chip;
  }
}

/// Read-only review for a word-ordering answer.
class QuestionArrangingWordReview extends StatelessWidget {
  const QuestionArrangingWordReview({
    required this.options,
    required this.userKeys,
    required this.correctKeys,
    required this.availableKeys,
    required this.isCorrect,
    super.key,
    this.style = const QuestionInputStyle(),
    this.userTitle = 'Your answer',
    this.correctTitle = 'Correct order',
    this.availableTitle = 'Available words',
    this.emptyAnswerText = 'Not answered',
  });

  final List<QuestionOption> options;
  final List<String> userKeys;
  final List<String> correctKeys;
  final List<String> availableKeys;
  final bool isCorrect;
  final QuestionInputStyle style;
  final String userTitle;
  final String correctTitle;
  final String availableTitle;
  final String emptyAnswerText;

  @override
  Widget build(BuildContext context) {
    final byKey = <String, QuestionOption>{
      for (final option in options) option.key: option,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _section(
          context,
          userTitle,
          userKeys,
          byKey,
          color: style.selectedColor ?? Theme.of(context).colorScheme.primary,
          emptyText: emptyAnswerText,
        ),
        if (!isCorrect && correctKeys.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _section(
            context,
            correctTitle,
            correctKeys,
            byKey,
            color: style.correctColor ?? Colors.green.shade700,
          ),
        ],
        if (availableKeys.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          _section(
            context,
            availableTitle,
            availableKeys,
            byKey,
            color: style.textColor ?? Theme.of(context).colorScheme.onSurface,
          ),
        ],
      ],
    );
  }

  Widget _section(
    BuildContext context,
    String title,
    List<String> keys,
    Map<String, QuestionOption> byKey, {
    required Color color,
    String? emptyText,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: <Widget>[
      Text(title, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 8),
      if (keys.isEmpty && emptyText != null)
        Text(emptyText, style: Theme.of(context).textTheme.bodyMedium)
      else
        Wrap(
          spacing: style.optionSpacing,
          runSpacing: style.optionSpacing,
          children: <Widget>[
            for (final key in keys)
              _RichContentChip(
                label: QuestionRichContent(
                  value: byKey[key]?.content ?? byKey[key]?.label ?? key,
                  text: byKey[key]?.label ?? key,
                  imageUrls: byKey[key]?.imageUrls,
                  textStyle: style.contentTextStyle?.copyWith(color: color),
                  imageHeight: 70,
                  shrinkWrap: true,
                ),
                side: style.borderColor ?? color,
              ),
          ],
        ),
    ],
  );
}

/// Fill-in-the-blank input driven by host-parsed segments and values.
typedef QuestionFillBlankTextBuilder =
    Widget Function(BuildContext context, String text);

typedef QuestionFillBlankFieldBuilder =
    Widget Function(BuildContext context, QuestionFillBlankFieldData data);

class QuestionFillBlankInput extends StatelessWidget {
  const QuestionFillBlankInput({
    required this.segments,
    required this.values,
    required this.enabled,
    required this.onChangedAt,
    super.key,
    this.correctValues,
    this.reviewMode = false,
    this.style = const QuestionInputStyle(),
    this.hintText = 'Answer',
    this.textBuilder,
    this.fieldBuilder,
    this.spacing = 4,
    this.runSpacing = 10,
  });

  final List<QuestionTextSegment> segments;
  final List<String> values;
  final bool enabled;
  final ValueChangedAt<String> onChangedAt;
  final List<String>? correctValues;
  final bool reviewMode;
  final QuestionInputStyle style;
  final String hintText;
  final QuestionFillBlankTextBuilder? textBuilder;
  final QuestionFillBlankFieldBuilder? fieldBuilder;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: spacing,
    runSpacing: runSpacing,
    children: <Widget>[
      for (final segment in segments)
        if (!segment.isSlot)
          textBuilder?.call(context, segment.value) ??
              Text.rich(
                TextSpan(
                  children: responseTextSpans(
                    segment.value,
                    style: style.contentTextStyle,
                  ),
                ),
              )
        else
          fieldBuilder?.call(
                context,
                QuestionFillBlankFieldData(
                  index: segment.slotIndex ?? 0,
                  value: _value(segment.slotIndex ?? 0),
                  enabled: enabled && !reviewMode,
                  correct: reviewMode ? _matches(segment.slotIndex ?? 0) : null,
                  onChanged: (value) =>
                      onChangedAt(segment.slotIndex ?? 0, value),
                ),
              ) ??
              _BlankField(
                index: segment.slotIndex ?? 0,
                value: _value(segment.slotIndex ?? 0),
                enabled: enabled && !reviewMode,
                hintText: hintText,
                style: style,
                isCorrect: reviewMode && _matches(segment.slotIndex ?? 0),
                onChanged: (value) =>
                    onChangedAt(segment.slotIndex ?? 0, value),
              ),
    ],
  );

  String _value(int index) =>
      index >= 0 && index < values.length ? values[index] : '';
  bool _matches(int index) =>
      correctValues != null &&
      index >= 0 &&
      index < correctValues!.length &&
      _value(index).trim().toLowerCase() ==
          correctValues![index].trim().toLowerCase();
}

typedef ValueChangedAt<T> = void Function(int index, T value);

class _BlankField extends StatelessWidget {
  const _BlankField({
    required this.index,
    required this.value,
    required this.enabled,
    required this.hintText,
    required this.style,
    required this.isCorrect,
    required this.onChanged,
  });
  final int index;
  final String value;
  final bool enabled;
  final String hintText;
  final QuestionInputStyle style;
  final bool isCorrect;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 132,
    child: TextFormField(
      key: ValueKey<int>(index),
      initialValue: value,
      enabled: enabled,
      onChanged: onChanged,
      textAlign: TextAlign.center,
      decoration: InputDecoration(
        hintText: hintText,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        border: UnderlineInputBorder(
          borderSide: BorderSide(
            color: isCorrect
                ? (style.correctColor ?? Colors.green)
                : (style.borderColor ?? Theme.of(context).colorScheme.outline),
            width: 2,
          ),
        ),
      ),
    ),
  );
}

/// Text with selectable word-bank slots (annotation-combine).
class QuestionAnnotationCombineInput extends StatelessWidget {
  const QuestionAnnotationCombineInput({
    required this.segments,
    required this.chips,
    required this.filled,
    required this.enabled,
    required this.onFill,
    required this.onClearSlot,
    super.key,
    this.style = const QuestionInputStyle(),
  });

  final List<QuestionTextSegment> segments;
  final List<String> chips;
  final List<String> filled;
  final bool enabled;
  final ValueChanged<String> onFill;
  final ValueChanged<int> onClearSlot;
  final QuestionInputStyle style;

  @override
  Widget build(BuildContext context) {
    final active = filled.indexWhere((value) => value.trim().isEmpty);
    final used = filled
        .map((value) => value.trim().toLowerCase())
        .where((value) => value.isNotEmpty)
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 8,
          children: <Widget>[
            for (final segment in segments)
              if (!segment.isSlot)
                Text.rich(
                  TextSpan(
                    children: responseTextSpans(
                      segment.value,
                      style: style.contentTextStyle,
                    ),
                  ),
                )
              else
                ActionChip(
                  label: Text(_slotLabel(segment.slotIndex ?? 0)),
                  onPressed: enabled && _slotHasValue(segment.slotIndex ?? 0)
                      ? () => onClearSlot(segment.slotIndex ?? 0)
                      : null,
                  backgroundColor: (segment.slotIndex ?? -1) == active
                      ? (style.selectedColor?.withValues(alpha: .14) ??
                            Theme.of(context).colorScheme.primaryContainer)
                      : style.backgroundColor,
                ),
          ],
        ),
        if (chips.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          Text('WORD BANK', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final chip in chips)
                ActionChip(
                  label: Text(chip),
                  onPressed:
                      enabled && !used.contains(chip.trim().toLowerCase())
                      ? () => onFill(chip)
                      : null,
                ),
            ],
          ),
        ],
      ],
    );
  }

  bool _slotHasValue(int index) =>
      index >= 0 && index < filled.length && filled[index].trim().isNotEmpty;
  String _slotLabel(int index) =>
      _slotHasValue(index) ? filled[index] : '________';
}

typedef QuestionAnnotationImageBuilder =
    Widget Function(BuildContext context, String imageUrl, double width);

typedef QuestionAnnotationZoneBuilder =
    Widget Function(
      BuildContext context,
      QuestionAnnotationHotspot hotspot,
      double width,
      double height,
    );

typedef QuestionAnnotationChipBuilder =
    Widget Function(
      BuildContext context,
      String label,
      bool placed,
      bool? correct,
      VoidCallback? onTap,
    );

/// Draggable word-bank labels placed onto hotspots in an image.
class QuestionAnnotationInput extends StatefulWidget {
  const QuestionAnnotationInput({
    required this.imageUrl,
    required this.hotspots,
    required this.bank,
    required this.placements,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.aspectRatio = 16 / 9,
    this.style = const QuestionInputStyle(),
    this.reviewMode = false,
    this.imageBuilder,
    this.zoneBuilder,
    this.chipBuilder,
    this.bankChipBuilder,
    this.zoneWidth = 104,
    this.zoneHeight = 40,
    this.bankColumns,
    this.fitImageWidth = false,
    this.snapRadiusPercent = 0,
  });

  final String imageUrl;
  final List<QuestionAnnotationHotspot> hotspots;
  final List<String> bank;
  final List<QuestionAnnotationPlacement> placements;
  final bool enabled;
  final ValueChanged<List<QuestionAnnotationPlacement>> onChanged;
  final double aspectRatio;
  final QuestionInputStyle style;
  final bool reviewMode;
  final QuestionAnnotationImageBuilder? imageBuilder;
  final QuestionAnnotationZoneBuilder? zoneBuilder;
  final QuestionAnnotationChipBuilder? chipBuilder;
  final QuestionAnnotationChipBuilder? bankChipBuilder;
  final double zoneWidth;
  final double zoneHeight;
  final int? bankColumns;
  final bool fitImageWidth;
  final double snapRadiusPercent;

  @override
  State<QuestionAnnotationInput> createState() =>
      _QuestionAnnotationInputState();
}

class _QuestionAnnotationInputState extends State<QuestionAnnotationInput> {
  String? _selectedLabel;
  final _boardKey = GlobalKey();
  double? _boardHeight;

  void _place(String label, QuestionAnnotationHotspot hotspot) {
    final next = <QuestionAnnotationPlacement>[
      ...widget.placements.where(
        (item) => item.label != label && item.label != hotspot.id,
      ),
      QuestionAnnotationPlacement(
        label: label,
        xPercent: hotspot.xPercent,
        yPercent: hotspot.yPercent,
      ),
    ];
    widget.onChanged(next);
    setState(() => _selectedLabel = null);
  }

  @override
  Widget build(BuildContext context) {
    final placed = widget.placements
        .map((item) => item.label.toLowerCase())
        .toSet();
    final board = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = widget.fitImageWidth
            ? (_boardHeight ?? width * 0.62)
            : width / widget.aspectRatio;
        if (widget.fitImageWidth) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final box =
                _boardKey.currentContext?.findRenderObject() as RenderBox?;
            if (box == null || !box.hasSize || !mounted) return;
            if (_boardHeight == box.size.height) return;
            setState(() => _boardHeight = box.size.height);
          });
        }
        return DragTarget<String>(
          onWillAcceptWithDetails: (_) =>
              widget.enabled &&
              !widget.reviewMode &&
              widget.snapRadiusPercent > 0,
          onAcceptWithDetails: (details) =>
              _snapDrop(details.data, details.offset, width, height),
          builder: (context, _, _) => SizedBox(
            key: _boardKey,
            width: width,
            height: widget.fitImageWidth ? null : height,
            child: Stack(
              fit: widget.fitImageWidth ? StackFit.loose : StackFit.expand,
              children: <Widget>[
                widget.imageBuilder?.call(context, widget.imageUrl, width) ??
                    Image.network(
                      widget.imageUrl,
                      width: width,
                      fit: widget.fitImageWidth
                          ? BoxFit.fitWidth
                          : BoxFit.contain,
                    ),
                for (final hotspot in widget.hotspots)
                  Positioned(
                    left: width * hotspot.xPercent / 100 - widget.zoneWidth / 2,
                    top:
                        height * hotspot.yPercent / 100 - widget.zoneHeight / 2,
                    child: DragTarget<String>(
                      onWillAcceptWithDetails: (_) =>
                          widget.enabled && !widget.reviewMode,
                      onAcceptWithDetails: (details) =>
                          _place(details.data, hotspot),
                      builder: (context, candidates, _) => GestureDetector(
                        onTap: widget.enabled && _selectedLabel != null
                            ? () => _place(_selectedLabel!, hotspot)
                            : null,
                        child:
                            widget.zoneBuilder?.call(
                              context,
                              hotspot,
                              widget.zoneWidth,
                              widget.zoneHeight,
                            ) ??
                            Container(
                              constraints: BoxConstraints(
                                minWidth: widget.zoneWidth,
                                minHeight: widget.zoneHeight,
                              ),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: candidates.isNotEmpty
                                    ? Theme.of(
                                        context,
                                      ).colorScheme.primaryContainer
                                    : Theme.of(context).colorScheme.surface
                                          .withValues(alpha: .9),
                                border: Border.all(
                                  color:
                                      widget.style.selectedColor ??
                                      Theme.of(context).colorScheme.primary,
                                ),
                                borderRadius: BorderRadius.circular(
                                  widget.style.radius,
                                ),
                              ),
                              child: Text(
                                _placementAt(hotspot)?.label ?? hotspot.label,
                                textAlign: TextAlign.center,
                              ),
                            ),
                      ),
                    ),
                  ),
                for (final placement in widget.placements)
                  Positioned(
                    left:
                        width * placement.xPercent / 100 - widget.zoneWidth / 2,
                    top:
                        height * placement.yPercent / 100 -
                        widget.zoneHeight / 2,
                    child:
                        widget.chipBuilder?.call(
                          context,
                          placement.label,
                          true,
                          placement.correct,
                          widget.enabled && !widget.reviewMode
                              ? () => widget.onChanged([
                                  for (final item in widget.placements)
                                    if (item != placement) item,
                                ])
                              : null,
                        ) ??
                        IgnorePointer(
                          child: Chip(
                            label: Text(placement.label),
                            backgroundColor: placement.correct == true
                                ? (widget.style.correctColor?.withValues(
                                        alpha: .2,
                                      ) ??
                                      Colors.green.shade100)
                                : placement.correct == false
                                ? (widget.style.incorrectColor?.withValues(
                                        alpha: .2,
                                      ) ??
                                      Colors.red.shade100)
                                : widget.style.backgroundColor,
                          ),
                        ),
                  ),
              ],
            ),
          ),
        );
      },
    );
    final bankItems = [
      for (final label in widget.bank.where(
        (label) => !placed.contains(label.toLowerCase()),
      ))
        Draggable<String>(
          data: label,
          maxSimultaneousDrags: widget.enabled && !widget.reviewMode ? 1 : 0,
          feedback: Material(
            elevation: 4,
            child:
                widget.bankChipBuilder?.call(
                  context,
                  label,
                  false,
                  null,
                  null,
                ) ??
                Chip(label: Text(label)),
          ),
          child:
              widget.bankChipBuilder?.call(
                context,
                label,
                false,
                null,
                widget.enabled && !widget.reviewMode
                    ? () => setState(
                        () => _selectedLabel = _selectedLabel == label
                            ? null
                            : label,
                      )
                    : null,
              ) ??
              ActionChip(
                label: Text(label),
                backgroundColor: _selectedLabel == label
                    ? widget.style.selectedColor?.withValues(alpha: .2)
                    : null,
                onPressed: widget.enabled && !widget.reviewMode
                    ? () => setState(
                        () => _selectedLabel = _selectedLabel == label
                            ? null
                            : label,
                      )
                    : null,
              ),
        ),
    ];
    return Column(
      children: <Widget>[
        if (widget.fitImageWidth)
          board
        else
          AspectRatio(aspectRatio: widget.aspectRatio, child: board),
        const SizedBox(height: 12),
        if (widget.bankColumns != null)
          GridView.count(
            crossAxisCount: widget.bankColumns!,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 3.4,
            children: bankItems,
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: bankItems),
      ],
    );
  }

  void _snapDrop(String label, Offset global, double width, double height) {
    final box = _boardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(global);
    final x = local.dx / width * 100;
    final y = local.dy / height * 100;
    QuestionAnnotationHotspot? nearest;
    var best = widget.snapRadiusPercent;
    for (final hotspot in widget.hotspots) {
      final dx = x - hotspot.xPercent;
      final dy = y - hotspot.yPercent;
      final value = math.sqrt(dx * dx + dy * dy);
      if (value <= best) {
        best = value;
        nearest = hotspot;
      }
    }
    if (nearest == null) return;
    _place(label, nearest);
  }

  QuestionAnnotationPlacement? _placementAt(QuestionAnnotationHotspot hotspot) {
    for (final placement in widget.placements) {
      if ((placement.xPercent - hotspot.xPercent).abs() < 2 &&
          (placement.yPercent - hotspot.yPercent).abs() < 2)
        return placement;
    }
    return null;
  }
}

/// Text response field used when a host performs speech recognition itself.
class QuestionSpeechInput extends StatelessWidget {
  const QuestionSpeechInput({
    required this.value,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.hintText = 'Type the recognized speech',
    this.recordControlBuilder,
    this.transcriptBuilder,
    this.showTextField = true,
    this.style = const QuestionInputStyle(),
  });
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final String hintText;
  final Widget Function(BuildContext context)? recordControlBuilder;
  final Widget Function(BuildContext context, String value)? transcriptBuilder;
  final bool showTextField;
  final QuestionInputStyle style;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      if (transcriptBuilder != null)
        transcriptBuilder!(context, value)
      else if (showTextField)
        TextFormField(
          initialValue: value,
          enabled: enabled,
          minLines: 2,
          maxLines: 6,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,
            alignLabelWithHint: true,
          ),
        ),
      if (recordControlBuilder != null) ...<Widget>[
        const SizedBox(height: 8),
        recordControlBuilder!(context),
      ],
    ],
  );
}

enum QuestionPauliLayout { exam, practice }

/// Shared timed arithmetic grid for Kraepelin and Pauli tests.
/// Timer, progression, scoring, and answer persistence remain host-owned.
class QuestionArithmeticGameInput extends StatelessWidget {
  const QuestionArithmeticGameInput({
    required this.columns,
    required this.answers,
    required this.activeColumn,
    required this.activeRow,
    required this.enabled,
    required this.onDigit,
    super.key,
    this.kind = 'Kraepelin',
    this.layout = QuestionPauliLayout.exam,
    this.columnsPerPage = 4,
    this.style = const QuestionInputStyle(),
  });

  final List<QuestionArithmeticColumn> columns;
  final List<List<int?>> answers;
  final int activeColumn;
  final int activeRow;
  final bool enabled;
  final ValueChanged<int> onDigit;
  final String kind;
  final QuestionPauliLayout layout;
  final int columnsPerPage;
  final QuestionInputStyle style;

  @override
  Widget build(BuildContext context) {
    final chunkSize = columnsPerPage < 1 ? 1 : columnsPerPage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(kind, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        for (var start = 0; start < columns.length; start += chunkSize)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (
                  var columnIndex = start;
                  columnIndex < columns.length &&
                      columnIndex < start + chunkSize;
                  columnIndex++
                )
                  _ArithmeticColumnView(
                    digits: columns[columnIndex].digits,
                    answers: columnIndex < answers.length
                        ? answers[columnIndex]
                        : const <int?>[],
                    active: columnIndex == activeColumn,
                    activeRow: activeRow,
                    style: style,
                    layout: layout,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (var digit = 0; digit <= 9; digit++)
              SizedBox(
                width: 48,
                child: FilledButton(
                  onPressed: enabled ? () => onDigit(digit) : null,
                  child: Text('$digit'),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ArithmeticColumnView extends StatelessWidget {
  const _ArithmeticColumnView({
    required this.digits,
    required this.answers,
    required this.active,
    required this.activeRow,
    required this.style,
    required this.layout,
  });
  final List<int> digits;
  final List<int?> answers;
  final bool active;
  final int activeRow;
  final QuestionInputStyle style;
  final QuestionPauliLayout layout;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var index = 0; index < digits.length; index++) {
      rows.add(
        Container(
          width: 38,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                style.backgroundColor ?? Theme.of(context).colorScheme.surface,
            border: Border.all(
              color:
                  style.borderColor ??
                  Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Text('${digits[index]}', style: style.headerTextStyle),
        ),
      );
      if (index < digits.length - 1) {
        final answer = index < answers.length ? answers[index] : null;
        final selectedRow = index == activeRow;
        rows.add(
          Container(
            width: 38,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active && selectedRow
                  ? (style.selectedColor?.withValues(alpha: .15) ??
                        Theme.of(context).colorScheme.primaryContainer)
                  : null,
              border: Border.all(
                color:
                    style.borderColor ??
                    Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Text(
              answer?.toString() ??
                  (layout == QuestionPauliLayout.practice ? '·' : ''),
            ),
          ),
        );
      }
    }
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Column(children: rows),
    );
  }
}

class QuestionKraepelinInput extends StatelessWidget {
  const QuestionKraepelinInput({
    required this.columns,
    required this.answers,
    required this.activeColumn,
    required this.activeRow,
    required this.enabled,
    required this.onDigit,
    super.key,
    this.style = const QuestionInputStyle(),
  });
  final List<QuestionArithmeticColumn> columns;
  final List<List<int?>> answers;
  final int activeColumn;
  final int activeRow;
  final bool enabled;
  final ValueChanged<int> onDigit;
  final QuestionInputStyle style;
  @override
  Widget build(BuildContext context) => QuestionArithmeticGameInput(
    kind: 'Kraepelin',
    columns: columns,
    answers: answers,
    activeColumn: activeColumn,
    activeRow: activeRow,
    enabled: enabled,
    onDigit: onDigit,
    style: style,
  );
}

class QuestionPauliInput extends StatelessWidget {
  const QuestionPauliInput({
    required this.columns,
    required this.answers,
    required this.activeColumn,
    required this.activeRow,
    required this.enabled,
    required this.onDigit,
    super.key,
    this.layout = QuestionPauliLayout.exam,
    this.style = const QuestionInputStyle(),
  });
  final List<QuestionArithmeticColumn> columns;
  final List<List<int?>> answers;
  final int activeColumn;
  final int activeRow;
  final bool enabled;
  final ValueChanged<int> onDigit;
  final QuestionPauliLayout layout;
  final QuestionInputStyle style;
  @override
  Widget build(BuildContext context) => QuestionArithmeticGameInput(
    kind: 'Pauli',
    columns: columns,
    answers: answers,
    activeColumn: activeColumn,
    activeRow: activeRow,
    enabled: enabled,
    onDigit: onDigit,
    layout: layout,
    style: style,
  );
}

Color _choiceBackground(
  BuildContext context,
  QuestionInputStyle style,
  QuestionAnswerState state,
) => switch (state) {
  QuestionAnswerState.correct =>
    style.correctBackgroundColor ?? Colors.green.shade50,
  QuestionAnswerState.incorrect =>
    style.incorrectBackgroundColor ??
        Theme.of(context).colorScheme.errorContainer,
  QuestionAnswerState.selected =>
    style.selectedColor?.withValues(alpha: .12) ??
        Theme.of(context).colorScheme.primaryContainer,
  QuestionAnswerState.dimmed =>
    style.dimmedColor?.withValues(alpha: .08) ??
        Theme.of(context).colorScheme.surfaceContainerLowest,
  QuestionAnswerState.idle =>
    style.backgroundColor ?? Theme.of(context).colorScheme.surface,
};
