import 'package:flutter/material.dart';

/// A package-neutral answer option. Map API payloads to this type in the host.
@immutable
class QuestionOption {
  const QuestionOption({
    required this.key,
    required this.label,
    this.content,
    this.imageUrls,
  });

  final String key;
  final String label;
  final Object? content;
  final List<String>? imageUrls;
}

/// Review state used to style selected, correct, and incorrect answers.
enum QuestionAnswerState { idle, selected, correct, incorrect, dimmed }

/// Optional visual overrides. Unset colors follow the active Material theme.
@immutable
class QuestionInputStyle {
  const QuestionInputStyle({
    this.backgroundColor,
    this.selectedColor,
    this.correctColor,
    this.incorrectColor,
    this.dimmedColor,
    this.borderColor,
    this.textColor,
    this.headerBackgroundColor,
    this.correctBackgroundColor,
    this.incorrectBackgroundColor,
    this.radius = 14,
    this.optionSpacing = 10,
    this.padding = const EdgeInsets.fromLTRB(14, 14, 14, 16),
    this.contentTextStyle,
    this.headerTextStyle,
  });

  final Color? backgroundColor;
  final Color? selectedColor;
  final Color? correctColor;
  final Color? incorrectColor;
  final Color? dimmedColor;
  final Color? borderColor;
  final Color? textColor;
  final Color? headerBackgroundColor;
  final Color? correctBackgroundColor;
  final Color? incorrectBackgroundColor;
  final double radius;
  final double optionSpacing;
  final EdgeInsets padding;
  final TextStyle? contentTextStyle;
  final TextStyle? headerTextStyle;
}

/// One row and its categories for a matrix question.
@immutable
class QuestionMatrixItem {
  const QuestionMatrixItem({
    required this.id,
    required this.content,
    this.imageUrls,
  });

  final String id;
  final String content;
  final List<String>? imageUrls;
}

/// A selectable matrix column.
@immutable
class QuestionMatrixCategory {
  const QuestionMatrixCategory({required this.id, required this.label});

  final int id;
  final String label;
}
