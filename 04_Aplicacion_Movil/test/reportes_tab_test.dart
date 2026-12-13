import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapp_mobile/core/api_client.dart';
import 'package:mediapp_mobile/features/reportes/reportes_tab.dart';

// HU-10: widget de reportes + CSV/PDF del cliente.

ApiClient _apiFake() {
  final cliente = MockClient((solicitud) async {
    final camino = solicitud.url.path;
    if (camino == '/reportes/asistencia.pdf') {
      return http.Response('%PDF-1.4 texto falso', 200);
    }
    if (camino == '/reportes/asistencia') {
      if (solicitud.url.queryParameters['formato'] == 'csv') {
        return http.Response(
          'profesional,reservadas\nDra. Prueba,2\n',
          200,
          headers: {'content-type': 'text/csv; charset=utf-8'},
        );
      }
      return http.Response(
        jsonEncode([
          {
            'profesional': 'Dra. Prueba',
            'reservadas': 2,
            'atendidas': 8,
            'canceladas': 1,
            'inasistencias': 1,
            'total': 12,
            'porcentaje_asistencia': 66.67,
          },
        ]),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    return http.Response('[]', 404);
  });
  return ApiClient(baseUrl: 'http://api.test', cliente: cliente);
}

Future<void> _bombear(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('el personal ve el reporte y la línea base del 33 %',
      (tester) async {
    await _bombear(
      tester,
      ReportesTab(api: _apiFake(), esPersonal: true),
    );

    expect(find.text('Dra. Prueba'), findsOneWidget);
    expect(find.text('Asistencia global: 66.7%'), findsOneWidget);
    expect(
      find.text('Sobre la línea base del proyecto (33%).'),
      findsOneWidget,
    );
    expect(find.text('Ver CSV'), findsOneWidget);
    expect(find.text('Generar PDF'), findsOneWidget);
  });

  testWidgets('Ver CSV muestra el contenido del endpoint', (tester) async {
    await _bombear(
      tester,
      ReportesTab(api: _apiFake(), esPersonal: true),
    );

    await tester.tap(find.text('Ver CSV'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Reporte en CSV'), findsOneWidget);
    expect(find.textContaining('profesional,reservadas'), findsOneWidget);
  });

  testWidgets('Generar PDF confirma la descarga válida', (tester) async {
    await _bombear(
      tester,
      ReportesTab(api: _apiFake(), esPersonal: true),
    );

    await tester.tap(find.text('Generar PDF'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('PDF generado'), findsOneWidget);
  });

  testWidgets('sin rol de personal se muestra el bloqueo', (tester) async {
    await _bombear(
      tester,
      ReportesTab(api: _apiFake(), esPersonal: false),
    );

    expect(find.textContaining('solo para el personal'), findsOneWidget);
    expect(find.text('Dra. Prueba'), findsNothing);
  });

  test('reporteAsistenciaCsv devuelve el texto CSV', () async {
    final csv = await _apiFake().reporteAsistenciaCsv();
    expect(csv, contains('profesional,reservadas'));
  });

  test('reporteAsistenciaPdf devuelve bytes %PDF', () async {
    final bytes = await _apiFake().reporteAsistenciaPdf();
    expect(utf8.decode(bytes), startsWith('%PDF'));
  });
}
