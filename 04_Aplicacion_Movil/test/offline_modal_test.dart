import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapp_mobile/features/reserva/offline_modal.dart';

const _textoOjo = 'Ojo: esta es una propuesta de cita; aún NO está reservada. '
    'Cuando conectes a Internet verificaremos si el cupo está libre';

void main() {
  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => mostrarModalOffline(
                  context,
                  propuestasPendientes: 2,
                ),
                child: const Text('Reservar hora'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Reservar hora'));
    await tester.pumpAndSettle();
  }

  testWidgets('muestra el texto exacto y el rótulo de propuesta', (tester) async {
    await abrir(tester);

    expect(find.byKey(modalOfflineKey), findsOneWidget);
    expect(find.text('Sin conexión a Internet'), findsOneWidget);
    expect(find.text(_textoOjo), findsOneWidget);
    expect(
      find.text('Propuesta de cita – pendiente de verificación'),
      findsOneWidget,
    );
    expect(find.text('Entendido'), findsOneWidget);
    expect(find.text('Continuar como propuesta'), findsOneWidget);
    expect(find.text('Intentar de nuevo'), findsOneWidget);
  });

  testWidgets('no se cierra al tocar fuera del cuadro', (tester) async {
    await abrir(tester);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(find.byKey(modalOfflineKey), findsOneWidget);
  });

  testWidgets('no se cierra con el botón Atrás', (tester) async {
    await abrir(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(modalOfflineKey), findsOneWidget);
  });

  testWidgets('solo se cierra con una acción explícita', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Continuar como propuesta'));
    await tester.pumpAndSettle();

    expect(find.byKey(modalOfflineKey), findsNothing);
  });

  testWidgets('las tres acciones devuelven su respuesta', (tester) async {
    for (final caso in {
      'Entendido': RespuestaOffline.entendido,
      'Continuar como propuesta': RespuestaOffline.propuesta,
      'Intentar de nuevo': RespuestaOffline.reintentar,
    }.entries) {
      RespuestaOffline? resultado;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    resultado = await mostrarModalOffline(
                      context,
                      propuestasPendientes: 0,
                    );
                  },
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(caso.key));
      await tester.pumpAndSettle();

      expect(resultado, caso.value, reason: 'Acción ${caso.key}');
    }
  });
}
