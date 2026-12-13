import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediapp_mobile/core/api_client.dart';
import 'package:mediapp_mobile/features/info/info_tab.dart';
import 'package:mediapp_mobile/features/seguimiento/seguimiento_tab.dart';

// HU-08/HU-09/HU-11: widgets de derivaciones, controles e info pública.

ApiClient _apiFake() {
  final cliente = MockClient((solicitud) async {
    final camino = solicitud.url.path;
    Object cuerpo;
    if (camino == '/derivaciones/mias') {
      cuerpo = [
        {
          'id': 5,
          'centro_destino': 'Hospital Comunal',
          'motivo': 'Control con especialista',
          'estado': 'SOLICITADA',
          'observaciones': null,
        },
      ];
    } else if (camino == '/controles') {
      cuerpo = [
        {
          'id': 3,
          'tipo': 'Hipertensión',
          'periodicidad_dias': 90,
          'proxima_fecha': '2027-01-15',
          'activo': true,
        },
      ];
    } else if (camino == '/info/posta') {
      cuerpo = {
        'id': 1,
        'nombre': 'Posta Los Aromos',
        'direccion': 'Camino rural 123',
        'telefono': '+56 9 1111 1111',
        'horario': 'Lunes a viernes 8:00 - 17:00',
      };
    } else if (camino == '/info/rondas') {
      cuerpo = [
        {
          'id': 1,
          'nombre': 'Ronda Norte',
          'dia_semana': 2,
          'hora_inicio': '09:00',
          'hora_fin': '12:00',
          'comuna': 'Comuna X',
          'sector': 'Sector Y',
        },
      ];
    } else if (camino == '/info/emergencias') {
      cuerpo = [
        {
          'id': 1,
          'nombre': 'SAMU',
          'telefono': '131',
          'descripcion': 'Emergencias médicas',
          'orden': 1,
        },
      ];
    } else {
      cuerpo = const <String, dynamic>{};
    }
    return http.Response(
      jsonEncode(cuerpo),
      200,
      headers: {'content-type': 'application/json'},
    );
  });
  return ApiClient(baseUrl: 'http://api.test', cliente: cliente);
}

Future<void> _bombear(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: widget)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('seguimiento muestra derivaciones y controles (HU-08/HU-09)',
      (tester) async {
    await _bombear(tester, SeguimientoTab(api: _apiFake()));

    expect(find.text('Hospital Comunal'), findsOneWidget);
    expect(find.text('Estado: Solicitada'), findsOneWidget);
    expect(find.text('Hipertensión'), findsOneWidget);
    expect(find.text('Nueva derivación'), findsOneWidget);
    expect(find.text('Nuevo control'), findsOneWidget);
    // Como paciente no se ofrece cambiar el estado.
    expect(find.text('Cambiar estado'), findsNothing);
  });

  testWidgets('el personal de salud sí puede cambiar el estado (HU-08B)',
      (tester) async {
    await _bombear(
      tester,
      SeguimientoTab(api: _apiFake(), esPersonal: true),
    );

    expect(find.text('Cambiar estado'), findsOneWidget);
  });

  testWidgets('información muestra posta, rondas y emergencias (HU-11)',
      (tester) async {
    await _bombear(tester, InfoTab(api: _apiFake()));

    expect(find.text('Posta Los Aromos'), findsOneWidget);
    expect(find.text('Dirección: Camino rural 123'), findsOneWidget);
    expect(find.text('Ronda Norte'), findsOneWidget);
    expect(find.textContaining('Martes'), findsOneWidget);
    expect(find.text('SAMU'), findsOneWidget);
    expect(find.textContaining('131'), findsOneWidget);
  });
}
