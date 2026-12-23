import 'package:absen_kelas/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Menampilkan halaman awal Absen Kelas', (WidgetTester tester) async {
    await tester.pumpWidget(const AbsenKelasApp());

    expect(find.text('Absen Kelas'), findsOneWidget);
  });
}
