import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mediapp_mobile/core/api_client.dart';

void main() {
  test('reservar envía Idempotency-Key y client_request_id', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response(
        jsonEncode({'id': 42, 'estado': 'PENDIENTE_OTP'}),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente)
      ..token = 'jwt-demo';

    final hora = await api.reservar(
      cupoId: 7,
      motivo: 'Control de presión',
      clientRequestId: 'uuid-1234',
    );

    expect(hora['id'], 42);
    expect(capturada.url.toString(), 'http://api.test/citas');
    expect(capturada.headers['Authorization'], 'Bearer jwt-demo');
    expect(capturada.headers['Idempotency-Key'], 'uuid-1234');
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    expect(cuerpo['cupo_id'], 7);
    expect(cuerpo['client_request_id'], 'uuid-1234');
    expect(cuerpo['motivo'], 'Control de presión');
  });

  test('sincronizar envía el lote FIFO y devuelve los resultados', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response(
        jsonEncode([
          {
            'client_request_id': 'a-1',
            'estado': 'CONFLICTO',
            'mensaje': 'La hora ya fue tomada',
            'alternativas': [
              {'cupo_id': 8, 'fecha': '2026-12-21', 'hora_inicio': '10:00'},
            ],
          },
        ]),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    final resultados = await api.sincronizar([
      {
        'client_request_id': 'a-1',
        'operacion': 'reservar_hora',
        'payload': {'motivo': 'Control', 'cupo_id': 3},
      },
    ]);

    expect(resultados.single['estado'], 'CONFLICTO');
    expect(capturada.url.toString(), 'http://api.test/sync/solicitudes');
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    expect((cuerpo['solicitudes'] as List), hasLength(1));
  });

  test('propaga el mensaje de error de la API', () async {
    final cliente = MockClient(
      (_) async => http.Response(
        jsonEncode({'detail': 'La hora ya fue tomada'}),
        409,
        headers: {'content-type': 'application/json'},
      ),
    );
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    await expectLater(
      api.reservar(cupoId: 1, motivo: 'Control', clientRequestId: 'x-1'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 409)
            .having((e) => e.message, 'message', 'La hora ya fue tomada'),
      ),
    );
  });

  test('health devuelve false cuando no hay conexión', () async {
    final cliente = MockClient((_) async => throw http.ClientException('caído'));
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    expect(await api.health(), isFalse);
  });

  test('health devuelve true con un 200', () async {
    final cliente = MockClient((_) async => http.Response('{"ok":true}', 200));
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    expect(await api.health(), isTrue);
  });

  test('cupos envía fecha y especialidad_id como query (P2-2)', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response('[]', 200);
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    await api.cupos(fecha: '2026-12-21', especialidadId: 3);

    expect(capturada.url.toString(), contains('/agenda/cupos'));
    expect(capturada.url.queryParameters['fecha'], '2026-12-21');
    expect(capturada.url.queryParameters['especialidad_id'], '3');
    expect(capturada.url.queryParameters['solo_disponibles'], 'true');
  });

  test('cupos sin filtros no envía fecha ni especialidad_id', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response('[]', 200);
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    await api.cupos();

    expect(capturada.url.queryParameters.containsKey('fecha'), isFalse);
    expect(
      capturada.url.queryParameters.containsKey('especialidad_id'),
      isFalse,
    );
  });

  test('cancelarCita hace POST con Idempotency-Key (P2-4)', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response(
        jsonEncode({'id': 9, 'estado': 'CANCELADA'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    final hora = await api.cancelarCita(9, clientRequestId: 'uuid-can');

    expect(hora['estado'], 'CANCELADA');
    expect(capturada.url.toString(), 'http://api.test/citas/9/cancelar');
    expect(capturada.headers['Idempotency-Key'], 'uuid-can');
  });

  test('reprogramarCita envía cupo_id e Idempotency-Key (P2-4)', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response(
        jsonEncode({'id': 9, 'estado': 'RESERVADA', 'cupo_id': 12}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    final hora = await api.reprogramarCita(
      9,
      cupoId: 12,
      clientRequestId: 'uuid-rep',
    );

    expect(hora['cupo_id'], 12);
    expect(capturada.url.path, '/citas/9/reprogramar');
    expect(capturada.headers['Idempotency-Key'], 'uuid-rep');
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    expect(cuerpo['cupo_id'], 12);
  });

  test('cambiarEstadoDerivacion hace PATCH con estado y observaciones', () async {
    late http.Request capturada;
    final cliente = MockClient((solicitud) async {
      capturada = solicitud;
      return http.Response(
        jsonEncode({'id': 5, 'estado': 'CONFIRMADA'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    final derivacion = await api.cambiarEstadoDerivacion(
      5,
      estado: 'CONFIRMADA',
      observaciones: 'Hora asignada por el hospital',
      clientRequestId: 'uuid-dv',
    );

    expect(derivacion['estado'], 'CONFIRMADA');
    expect(capturada.method, 'PATCH');
    expect(capturada.url.path, '/derivaciones/5/estado');
    final cuerpo = jsonDecode(capturada.body) as Map<String, dynamic>;
    expect(cuerpo['estado'], 'CONFIRMADA');
    expect(cuerpo['observaciones'], 'Hora asignada por el hospital');
    expect(cuerpo['client_request_id'], 'uuid-dv');
  });

  test('misDerivaciones y misControles consultan los endpoints del usuario',
      () async {
    final rutas = <String>[];
    final cliente = MockClient((solicitud) async {
      rutas.add(solicitud.url.path);
      return http.Response('[]', 200);
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    await api.misDerivaciones();
    await api.misControles();

    expect(rutas, ['/derivaciones/mias', '/controles']);
  });

  test('info pública consulta posta, rondas y emergencias (HU-11)', () async {
    final rutas = <String>[];
    final cliente = MockClient((solicitud) async {
      rutas.add(solicitud.url.path);
      if (solicitud.url.path.endsWith('/posta')) {
        return http.Response(
          jsonEncode({'id': 1, 'nombre': 'Posta Los Aromos'}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('[]', 200);
    });
    final api = ApiClient(baseUrl: 'http://api.test', cliente: cliente);

    final posta = await api.infoPosta();
    await api.rondas();
    await api.emergencias();

    expect(posta['nombre'], 'Posta Los Aromos');
    expect(rutas, ['/info/posta', '/info/rondas', '/info/emergencias']);
  });
}
