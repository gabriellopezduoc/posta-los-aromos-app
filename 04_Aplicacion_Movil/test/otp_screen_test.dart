import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapp_mobile/core/api_client.dart';
import 'package:mediapp_mobile/features/otp/otp_screen.dart';

// P2-3: prueba de widget de la pantalla OTP (HU-04C / CA-05.5-.7).

Map<String, dynamic> _estadoOtp() => {
      'estado': 'PENDIENTE_OTP',
      'canal': 'SMS',
      'expira_en': DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 9))
          .toIso8601String(),
      'intentos_restantes': 2,
      'reenvios_restantes': 1,
      'mensaje': 'Ingresa el código que enviamos a tu SMS.',
    };

ApiClient _apiFake({void Function(http.Request)? alConfirmar}) {
  final cliente = MockClient((solicitud) async {
    final camino = solicitud.url.path;
    if (solicitud.method == 'GET' && camino.endsWith('/estado-otp')) {
      return http.Response(
        jsonEncode(_estadoOtp()),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (solicitud.method == 'POST' && camino.endsWith('/confirmar-codigo')) {
      alConfirmar?.call(solicitud);
      return http.Response(
        jsonEncode({'id': 42, 'estado': 'CONFIRMADA'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (solicitud.method == 'POST' && camino.endsWith('/reenviar-codigo')) {
      return http.Response(
        jsonEncode({'mensaje': 'Código reenviado'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response('{"detail":"no encontrado"}', 404);
  });
  return ApiClient(baseUrl: 'http://api.test', cliente: cliente);
}

Future<void> _abrirOtp(WidgetTester tester, ApiClient api) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => OtpScreen(api: api, horaId: 42),
              ),
            ),
            child: const Text('Abrir OTP'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir OTP'));
  // Pumps manuales: la pantalla usa un Timer periódico de 1 s, por lo que
  // pumpAndSettle nunca terminaría.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('muestra rótulo, vigencia, intentos y reenvíos', (tester) async {
    await _abrirOtp(tester, _apiFake());

    expect(find.text('Propuesta de cita – pendiente de verificación'),
        findsOneWidget);
    expect(find.text('Código de 6 dígitos'), findsOneWidget);
    expect(find.text('Código vigente'), findsOneWidget);
    expect(find.text('Intentos'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Reenvíos'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('Confirmar hora'), findsOneWidget);
    expect(find.text('Reenviar código'), findsOneWidget);
  });

  testWidgets('rechaza un código demasiado corto sin llamar a la API',
      (tester) async {
    var confirmado = false;
    await _abrirOtp(
      tester,
      _apiFake(alConfirmar: (_) => confirmado = true),
    );

    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('Confirmar hora'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Ingresa el código de 6 dígitos'), findsOneWidget);
    expect(confirmado, isFalse);
  });

  testWidgets('confirma la hora con el código correcto', (tester) async {
    http.Request? solicitudConfirmar;
    await _abrirOtp(
      tester,
      _apiFake(alConfirmar: (s) => solicitudConfirmar = s),
    );

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Confirmar hora'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(solicitudConfirmar, isNotNull);
    final cuerpo =
        jsonDecode(solicitudConfirmar!.body) as Map<String, dynamic>;
    expect(cuerpo['codigo'], '123456');
    expect(find.text('Hora confirmada'), findsWidgets);

    await tester.tap(find.text('Listo'));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(find.byType(OtpScreen), findsNothing);
  });

  testWidgets('reenviando muestra el aviso de la API', (tester) async {
    await _abrirOtp(tester, _apiFake());

    await tester.tap(find.text('Reenviar código'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Código reenviado'), findsOneWidget);
  });
}
