import 'package:ar_tryon_view_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('offers bundled products and custom models', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('3D glasses'), findsOneWidget);
    expect(find.text('Left wrist watch'), findsOneWidget);
    expect(find.text('Place stool'), findsOneWidget);
    expect(find.text('Show PNG'), findsOneWidget);
    expect(find.text('Choose .glb and place in AR'), findsOneWidget);
  });
}
