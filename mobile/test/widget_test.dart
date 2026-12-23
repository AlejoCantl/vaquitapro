import 'package:flutter_test/flutter_test.dart';
import 'package:vaquitapro/core/di/service_locator.dart';
import 'package:vaquitapro/main.dart';
import 'package:vaquitapro/presentation/controllers/vaquita_controller.dart';

void main() {
  testWidgets('VaquitaProApp renders empty state and loads Guatapé sample trip',
      (WidgetTester tester) async {
    final controller = VaquitaController(AppDependencies.inMemory());
    await controller.refreshGroups();

    await tester.pumpWidget(VaquitaProApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('VaquitaPro'), findsOneWidget);
    expect(find.text('Probar con ejemplo (Guatapé)'), findsOneWidget);

    await tester.tap(find.text('Probar con ejemplo (Guatapé)'));
    await tester.pumpAndSettle();

    expect(find.text('Paseo a Guatapé'), findsOneWidget);
    expect(find.text('Cabaña fin de semana'), findsOneWidget);

    await tester.tap(find.text('Saldos'));
    await tester.pumpAndSettle();

    expect(find.text('Plan óptimo de pagos'), findsOneWidget);
  });
}
