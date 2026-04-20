import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/main.dart';

void main() {
  testWidgets('App boots', (WidgetTester tester) async {
    await tester.pumpWidget(const AnbuShreeApp());
    await tester.pump();

    expect(find.textContaining('AnbuShree'), findsWidgets);
  });
}
