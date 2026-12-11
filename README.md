# flutter_question_kit

Standalone Flutter package for reusable question content and answer input widgets.

Install with `flutter pub add flutter_question_kit` or add the package to your
`pubspec.yaml`. The package is hosted on pub.dev; applications do not need to
depend on the Git repository directly.

## Add to a Flutter project

```yaml
dependencies:
  flutter_question_kit: ^0.1.0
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

Set `multiple: true` for MCA-style checkbox selection. `QuestionMultipleChoiceInput` additionally renders an optional stem and the “Pilih tepat N jawaban” hint.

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

## Ownership boundary

The package owns reusable rendering and answer input. Each host app maps its API models to these value types and owns answer persistence/scoring, navigation, timers, and app-specific CDN resolution. Colors, text styles, spacing, and shape can be customized with `QuestionInputStyle` or the active Material theme.
