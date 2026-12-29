import 'package:flutter/material.dart';

/// A package-neutral answer option. Map API payloads to this type in the host.
@immutable
class QuestionOption {
  const QuestionOption({
    required this.key,
    required this.label,
    this.content,
    this.imageUrls,
    this.score,
  });

  final String key;
  final String label;
  final Object? content;
  final List<String>? imageUrls;
  final int? score;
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

/// Rich text or an editable slot in fill-blank / annotation-combine prompts.
@immutable
class QuestionTextSegment {
  const QuestionTextSegment.text(this.value) : slotIndex = null, isSlot = false;
  const QuestionTextSegment.slot(this.slotIndex) : value = '', isSlot = true;

  final String value;
  final int? slotIndex;
  final bool isSlot;
}

/// A drop target on an annotated image, positioned in percentages.
@immutable
class QuestionAnnotationHotspot {
  const QuestionAnnotationHotspot({
    required this.id,
    required this.label,
    required this.xPercent,
    required this.yPercent,
  });

  final String id;
  final String label;
  final double xPercent;
  final double yPercent;
}

/// A placed label on an annotated image.
@immutable
class QuestionAnnotationPlacement {
  const QuestionAnnotationPlacement({
    required this.label,
    required this.xPercent,
    required this.yPercent,
    this.correct,
  });

  final String label;
  final double xPercent;
  final double yPercent;
  final bool? correct;
}

/// Two adjacent digits used by Pauli and Kraepelin-style arithmetic games.
@immutable
class QuestionArithmeticColumn {
  const QuestionArithmeticColumn({required this.digits});
  final List<int> digits;
}

/// One left/right pair for a matching-word question.
@immutable
class QuestionMatchingPair {
  const QuestionMatchingPair({
    required this.id,
    required this.left,
    required this.right,
  });

  final String id;
  final String left;
  final String right;
}

/// Visual status for a matching card or connector.
enum QuestionMatchingStatus { idle, active, connected, correct, incorrect }

/// Fill-blank field metadata passed to a host field builder.
@immutable
class QuestionFillBlankFieldData {
  const QuestionFillBlankFieldData({
    required this.index,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.correct,
  });

  final int index;
  final String value;
  final bool enabled;
  final bool? correct;
  final ValueChanged<String> onChanged;
}
