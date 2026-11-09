
import 'package:flutter_test/flutter_test.dart';
import 'package:foodwise/main.dart';

void main() {
  testWidgets('FoodWise menampilkan halaman pemeriksaan database',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const FoodWiseApp(
      ),
    );

    expect(find.text('FoodWise'), findsOneWidget);
    expect(find.text('Pemeriksaan database'), findsOneWidget);
  });
}
