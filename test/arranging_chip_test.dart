import 'package:flutter/material.dart';
import 'package:flutter_question_kit/flutter_question_kit.dart';
import 'package:flutter_test/flutter_test.dart';

const _options = <QuestionOption>[
  QuestionOption(key: 'a', label: 'Bye'),
  QuestionOption(key: 'b', label: '<b>see</b> you'),
  QuestionOption(key: 'c', label: r'$\frac{1}{2}$'),
  QuestionOption(key: 'd', label: r'$$\sqrt{x^2 + 1}$$'),
  QuestionOption(
    key: 'e',
    label: '',
    imageUrls: <String>['https://example.com/a.png'],
  ),
];

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets('default arranging chips lay out and respond to taps', (
    tester,
  ) async {
    final added = <String>[];
    await _pump(
      tester,
      QuestionArrangingWordInput(
        options: _options,
        selectedKeys: const <String>[],
        enabled: true,
        onAdd: added.add,
        onRemoveAt: (_) {},
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byType(QuestionRichContent).first).width,
      lessThan(200),
    );

    await tester.tap(find.text('Bye'));
    expect(added, <String>['a']);
  });

  testWidgets('arranging review chips lay out', (tester) async {
    final keys = <String>[for (final option in _options) option.key];
    await _pump(
      tester,
      QuestionArrangingWordReview(
        options: _options,
        userKeys: keys,
        correctKeys: keys,
        availableKeys: keys,
        isCorrect: false,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(
      find.byType(QuestionRichContent),
      findsNWidgets(_options.length * 3),
    );
  });

  testWidgets('rich content still fills the width by default', (tester) async {
    await _pump(
      tester,
      const Align(
        alignment: Alignment.topLeft,
        child: QuestionRichContent(value: 'Hello'),
      ),
    );
    expect(tester.getSize(find.byType(QuestionRichContent)).width, 800);
  });
}
