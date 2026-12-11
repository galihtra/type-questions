import 'package:flutter/material.dart';

import 'question_models.dart';
import 'question_rich_content.dart';

typedef QuestionChoiceTileBuilder =
    Widget Function(
      BuildContext context,
      QuestionOption option,
      QuestionAnswerState state,
      bool selected,
      bool enabled,
      VoidCallback onTap,
    );

/// Single or multiple selection option renderer, including answer review.
class QuestionChoiceInput extends StatelessWidget {
  const QuestionChoiceInput({
    required this.options,
    required this.selectedKeys,
    required this.enabled,
    required this.onChanged,
    super.key,
    this.multiple = false,
    this.reviewMode = false,
    this.correctKeys = const <String>{},
    this.isCorrect,
    this.style = const QuestionInputStyle(),
    this.disabledKeys = const <String>{},
    this.tileBuilder,
  });

  final List<QuestionOption> options;
  final Set<String> selectedKeys;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final bool multiple;
  final bool reviewMode;
  final Set<String> correctKeys;
  final bool? isCorrect;
  final QuestionInputStyle style;
  final Set<String> disabledKeys;
  final QuestionChoiceTileBuilder? tileBuilder;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return const _EmptyQuestion(message: 'Pilihan jawaban belum tersedia.');
    }
    final colors = _Colors.from(context, style);
    return Column(
      children: <Widget>[
        for (var index = 0; index < options.length; index++) ...<Widget>[
          if (index > 0) SizedBox(height: style.optionSpacing),
          _buildTile(context, options[index], colors),
        ],
      ],
    );
  }

  Widget _buildTile(
    BuildContext context,
    QuestionOption option,
    _Colors colors,
  ) {
    final selected = selectedKeys.contains(option.key);
    final canChange =
        enabled && (selected || !disabledKeys.contains(option.key));
    final onTap = () => onChanged(option.key);
    return tileBuilder?.call(
          context,
          option,
          _state(option.key),
          selected,
          canChange,
          onTap,
        ) ??
        _ChoiceTile(
          option: option,
          selected: selected,
          state: _state(option.key),
          multiple: multiple,
          enabled: canChange,
          colors: colors,
          style: style,
          onTap: onTap,
        );
  }

  QuestionAnswerState _state(String key) {
    final selected = selectedKeys.contains(key);
    if (!reviewMode) {
      return selected ? QuestionAnswerState.selected : QuestionAnswerState.idle;
    }
    if (correctKeys.contains(key) || (isCorrect == true && selected)) {
      return QuestionAnswerState.correct;
    }
    return selected
        ? QuestionAnswerState.incorrect
        : QuestionAnswerState.dimmed;
  }
}

/// Multiple choice with an optional stem and exact selection count.
class QuestionMultipleChoiceInput extends StatelessWidget {
  const QuestionMultipleChoiceInput({
    required this.options,
    required this.selectedKeys,
    required this.enabled,
    required this.onToggle,
    super.key,
    this.stem,
    this.stemContent,
    this.stemImageUrls,
    this.requiredSelectCount = 0,
    this.reviewMode = false,
    this.correctKeys = const <String>{},
    this.isCorrect,
    this.style = const QuestionInputStyle(),
    this.selectionHintBuilder,
    this.tileBuilder,
  });

  final List<QuestionOption> options;
  final Set<String> selectedKeys;
  final bool enabled;
  final ValueChanged<String> onToggle;
  final String? stem;
  final Object? stemContent;
  final List<String>? stemImageUrls;
  final int requiredSelectCount;
  final bool reviewMode;
  final Set<String> correctKeys;
  final bool? isCorrect;
  final QuestionInputStyle style;
  final Widget Function(BuildContext context, int count)? selectionHintBuilder;
  final QuestionChoiceTileBuilder? tileBuilder;

  @override
  Widget build(BuildContext context) {
    final count = requiredSelectCount > 0
        ? requiredSelectCount
        : (reviewMode ? correctKeys.length : 0);
    final effectiveStyle = style;
    final colors = _Colors.from(context, style);
    final disabledKeys = count > 0 && selectedKeys.length >= count
        ? options
              .where((option) => !selectedKeys.contains(option.key))
              .map((option) => option.key)
              .toSet()
        : const <String>{};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if ((stem?.trim().isNotEmpty ?? false) ||
            stemContent != null) ...<Widget>[
          Container(
            padding: style.padding,
            decoration: BoxDecoration(
              color:
                  style.backgroundColor ??
                  Theme.of(context).colorScheme.surface,
              border: Border.all(color: colors.border),
              borderRadius: BorderRadius.circular(style.radius),
            ),
            child: QuestionRichContent(
              value: stemContent ?? stem,
              text: stem,
              imageUrls: stemImageUrls,
              textStyle: style.contentTextStyle,
            ),
          ),
          SizedBox(height: style.optionSpacing + 4),
        ],
        QuestionChoiceInput(
          options: options,
          selectedKeys: selectedKeys,
          enabled: enabled,
          onChanged: onToggle,
          multiple: true,
          reviewMode: reviewMode,
          correctKeys: correctKeys,
          isCorrect: isCorrect,
          style: effectiveStyle,
          disabledKeys: disabledKeys,
          tileBuilder: tileBuilder,
        ),
        if (!reviewMode && count > 0) ...<Widget>[
          SizedBox(height: style.optionSpacing + 6),
          selectionHintBuilder?.call(context, count) ??
              Text(
                'Pilih tepat $count jawaban',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.secondaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
        ],
      ],
    );
  }
}

/// Responsive matrix answer table. The host owns serialization of selections.
class QuestionMatrixInput extends StatelessWidget {
  const QuestionMatrixInput({
    required this.items,
    required this.categories,
    required this.selections,
    required this.enabled,
    required this.onSelect,
    super.key,
    this.reviewMode = false,
    this.correctSelections = const <String, int>{},
    this.style = const QuestionInputStyle(),
    this.emptyMessage = 'Soal matriks belum tersedia.',
    this.firstColumnLabel = 'Item',
  });

  final List<QuestionMatrixItem> items;
  final List<QuestionMatrixCategory> categories;
  final Map<String, int> selections;
  final bool enabled;
  final void Function(String itemId, int categoryId) onSelect;
  final bool reviewMode;
  final Map<String, int> correctSelections;
  final QuestionInputStyle style;
  final String emptyMessage;
  final String firstColumnLabel;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty || categories.isEmpty) {
      return _EmptyQuestion(message: emptyMessage);
    }
    final colors = _Colors.from(context, style);
    return Table(
      border: TableBorder.all(color: colors.border),
      columnWidths: <int, TableColumnWidth>{
        0: const FlexColumnWidth(3),
        for (var i = 0; i < categories.length; i++)
          i + 1: const FlexColumnWidth(1),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: <TableRow>[
        TableRow(
          decoration: BoxDecoration(color: colors.headerBackground),
          children: <Widget>[
            _header(context, firstColumnLabel),
            for (final category in categories) _header(context, category.label),
          ],
        ),
        for (var i = 0; i < items.length; i++)
          _itemRow(context, items[i], i, colors),
      ],
    );
  }

  TableRow _itemRow(
    BuildContext context,
    QuestionMatrixItem item,
    int index,
    _Colors colors,
  ) {
    final selected = selections[item.id];
    final correct = correctSelections[item.id];
    final rowCorrect = selected != null && selected == correct;
    final rowColor = reviewMode && correct != null
        ? (rowCorrect ? colors.correctBackground : colors.incorrectBackground)
        : colors.background;
    return TableRow(
      decoration: BoxDecoration(color: rowColor),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('${index + 1}. ', style: style.headerTextStyle),
              Expanded(
                child: QuestionRichContent(
                  value: item.content,
                  imageUrls: item.imageUrls,
                  textStyle: style.contentTextStyle,
                ),
              ),
            ],
          ),
        ),
        for (final category in categories)
          _matrixCell(context, item.id, category, selected, correct, colors),
      ],
    );
  }

  Widget _matrixCell(
    BuildContext context,
    String itemId,
    QuestionMatrixCategory category,
    int? selected,
    int? correct,
    _Colors colors,
  ) {
    final picked = selected == category.id;
    final answerKey = correct == category.id;
    final markedWrong = reviewMode && picked && correct != null && !answerKey;
    final markedRight = reviewMode && answerKey;
    final color = markedWrong
        ? colors.incorrect
        : markedRight
        ? colors.correct
        : colors.selected;
    return Center(
      child: InkWell(
        onTap: enabled && category.id > 0
            ? () => onSelect(itemId, category.id)
            : null,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                picked || markedRight
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 22,
                color: color,
              ),
              if (markedRight)
                Icon(Icons.check_rounded, size: 14, color: color),
              if (markedWrong)
                Icon(Icons.close_rounded, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String label) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: 1,
        style:
            style.headerTextStyle ??
            Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.option,
    required this.selected,
    required this.state,
    required this.multiple,
    required this.enabled,
    required this.colors,
    required this.style,
    required this.onTap,
  });

  final QuestionOption option;
  final bool selected;
  final QuestionAnswerState state;
  final bool multiple;
  final bool enabled;
  final _Colors colors;
  final QuestionInputStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tileColor = switch (state) {
      QuestionAnswerState.correct => colors.correctBackground,
      QuestionAnswerState.incorrect => colors.incorrectBackground,
      QuestionAnswerState.selected => colors.selectedBackground,
      QuestionAnswerState.dimmed => colors.dimmedBackground,
      QuestionAnswerState.idle => colors.background,
    };
    final borderColor = switch (state) {
      QuestionAnswerState.correct => colors.correct,
      QuestionAnswerState.incorrect => colors.incorrect,
      QuestionAnswerState.selected => colors.selected,
      QuestionAnswerState.dimmed => colors.border,
      QuestionAnswerState.idle => colors.border,
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(style.radius),
        child: Ink(
          padding: style.padding,
          decoration: BoxDecoration(
            color: tileColor,
            borderRadius: BorderRadius.circular(style.radius),
            border: Border.all(color: borderColor, width: selected ? 1.8 : 1),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                multiple
                    ? (selected
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded)
                    : (selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded),
                size: 22,
                color: borderColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: QuestionRichContent(
                  value: option.content ?? option.label,
                  text: option.label,
                  imageUrls: option.imageUrls,
                  textStyle: style.contentTextStyle?.copyWith(
                    color: colors.text,
                  ),
                  imageHeight: 150,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyQuestion extends StatelessWidget {
  const _EmptyQuestion({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: Text(message)),
  );
}

class _Colors {
  const _Colors({
    required this.background,
    required this.selectedBackground,
    required this.correctBackground,
    required this.incorrectBackground,
    required this.dimmedBackground,
    required this.border,
    required this.selected,
    required this.correct,
    required this.incorrect,
    required this.text,
    required this.secondaryText,
    required this.headerBackground,
  });
  final Color background;
  final Color selectedBackground;
  final Color correctBackground;
  final Color incorrectBackground;
  final Color dimmedBackground;
  final Color border;
  final Color selected;
  final Color correct;
  final Color incorrect;
  final Color text;
  final Color secondaryText;
  final Color headerBackground;

  factory _Colors.from(BuildContext context, QuestionInputStyle style) {
    final scheme = Theme.of(context).colorScheme;
    return _Colors(
      background: style.backgroundColor ?? scheme.surface,
      selectedBackground:
          style.selectedColor?.withValues(alpha: .12) ??
          scheme.primaryContainer,
      correctBackground:
          style.correctBackgroundColor ??
          style.correctColor?.withValues(alpha: .12) ??
          Colors.green.shade50,
      incorrectBackground:
          style.incorrectBackgroundColor ??
          style.incorrectColor?.withValues(alpha: .12) ??
          scheme.errorContainer,
      dimmedBackground:
          style.dimmedColor?.withValues(alpha: .08) ??
          scheme.surfaceContainerLowest,
      border: style.borderColor ?? scheme.outlineVariant,
      selected: style.selectedColor ?? scheme.primary,
      correct: style.correctColor ?? Colors.green.shade700,
      incorrect: style.incorrectColor ?? scheme.error,
      text: style.textColor ?? scheme.onSurface,
      secondaryText: scheme.onSurfaceVariant,
      headerBackground:
          style.headerBackgroundColor ??
          style.backgroundColor?.withValues(alpha: .5) ??
          scheme.surfaceContainerLow,
    );
  }
}
