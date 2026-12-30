# flutter_question_kit

Standalone Flutter package for reusable question content, question-type inputs,
and arithmetic-game boards.

Install with `flutter pub add flutter_question_kit` or add the package to your
`pubspec.yaml`. The package is hosted on pub.dev; applications do not need to
depend on the Git repository directly.

## Add to a Flutter project

```yaml
dependencies:
  flutter_question_kit: ^0.3.1
```

## Rich question content

```dart
import 'package:flutter_question_kit/flutter_question_kit.dart';

QuestionRichContent(
  value: questionPayload,
  textStyle: Theme.of(context).textTheme.bodyLarge,
  // Supply CMS-resolved URLs if the app uses relative asset paths/CDNs.
  imageUrls: resolvedImageUrls,
)
```

## MCQ and MCA

Map each app's API response to the package-neutral `QuestionOption` model.

```dart
final options = <QuestionOption>[
  const QuestionOption(key: 'A', label: 'Pilihan A'),
  const QuestionOption(key: 'B', label: 'Pilihan B'),
];

QuestionChoiceInput(
  options: options,
  selectedKeys: selectedKeys,
  enabled: true,
  onChanged: onOptionSelected,
  reviewMode: isReview,
  correctKeys: correctKeys,
  style: const QuestionInputStyle(selectedColor: Colors.teal),
)
```

Set `multiple: true` for MCA-style checkbox selection. `QuestionMultipleChoiceInput` additionally renders an optional stem and the “Pilih tepat N jawaban” hint. `QuestionScoreChoiceInput` supports weighted MCQ scores.

## Matrix

```dart
QuestionMatrixInput(
  items: const [QuestionMatrixItem(id: '1', content: 'Pernyataan')],
  categories: const [
    QuestionMatrixCategory(id: 1, label: 'Benar'),
    QuestionMatrixCategory(id: 2, label: 'Salah'),
  ],
  selections: selections,
  correctSelections: correctSelections,
  enabled: true,
  reviewMode: isReview,
  onSelect: onMatrixSelection,
)
```

## Matching words

```dart
QuestionMatchingInput(
  pairs: const [
    QuestionMatchingPair(id: '1', left: 'Hello', right: 'Halo'),
    QuestionMatchingPair(id: '2', left: 'Thanks', right: 'Terima kasih'),
  ],
  selected: selections,
  enabled: true,
  reviewMode: isReview,
  shuffleSeed: step,
  onChanged: onMatchingChanged,
)
```

## Ownership boundary

## Other question types

The package includes reusable components for these types:

| Type | Component | Host supplies |
| --- | --- | --- |
| MCQ / MCA | `QuestionChoiceInput`, `QuestionMultipleChoiceInput` | `QuestionOption`, selection state, callbacks |
| MCQ score | `QuestionScoreChoiceInput` | option scores and correct keys |
| Matrix | `QuestionMatrixInput` | rows, categories, selections |
| Writing | `QuestionWritingInput` | prompt, text state, optional review data |
| Arranging words | `QuestionArrangingWordInput` | word bank, order, add/remove callbacks |
| Fill in the blank | `QuestionFillBlankInput` | parsed text/slot segments and answer state |
| Annotation image | `QuestionAnnotationInput` | image URL, hotspot coordinates, placements |
| Annotation combine | `QuestionAnnotationCombineInput` | sentence segments, word bank, filled slots |
| Speech response | `QuestionSpeechInput` | recognized text and optional recording control |
| Matching words | `QuestionMatchingInput` | pairs, selections, shuffle seed, review mode |
| Kraepelin / Pauli | `QuestionKraepelinInput`, `QuestionPauliInput` | digit columns, answers, active position, timer and scoring state |

Example fill-blank input:

```dart
QuestionFillBlankInput(
  segments: const [
    QuestionTextSegment.text('The capital is '),
    QuestionTextSegment.slot(0),
    QuestionTextSegment.text('.'),
  ],
  values: answers,
  enabled: true,
  onChangedAt: (index, value) => updateAnswer(index, value),
)
```

Example arithmetic board:

```dart
QuestionKraepelinInput(
  columns: const [QuestionArithmeticColumn(digits: [3, 5, 2, 7])],
  answers: answers,
  activeColumn: column,
  activeRow: row,
  enabled: true,
  onDigit: submitDigit,
)
```

The package owns reusable presentation and interactions. Each host app maps its API models to these value types and owns answer persistence/scoring, navigation, timers, speech-recognition plugins, and app-specific CDN resolution. Colors, text styles, spacing, and shape can be customized with `QuestionInputStyle` or the active Material theme.
