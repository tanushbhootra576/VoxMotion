import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_rescue_app/main.dart';

void main() {
  testWidgets('renders tactical command header', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: VoxMotionApp()));
    await tester.pumpAndSettle();

    expect(find.text('VOXMOTION CMD TERM'), findsOneWidget);
  });
}
