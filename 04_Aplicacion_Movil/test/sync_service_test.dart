import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mediapp_mobile/core/api_client.dart';
import 'package:mediapp_mobile/core/conectividad.dart';
import 'package:mediapp_mobile/core/propuestas.dart';
import 'package:mediapp_mobile/core/sync_service.dart';

PropuestaLocal crear(int cupoId) => PropuestaLocal(
      clientRequestId: nuevoClientRequestId(),
      cupoId: cupoId,
      motivo: 'Consulta $cupoId',
      fecha: '2026-12-20',
      horaInicio: '09:30',
    );

http.Response json(Object? cuerpo, int codigo) => http.Response(
      jsonEncode(cuerpo),
      codigo,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Simula la API: `/health` según [online] y `/sync/solicitudes` con [resultados].
void main() {
  late bool online;
  late List<String> idsRecibidos;
  late List<Map<String, dynamic>> resultados;
  late int codigoSync;

  ApiClient apiSimulada() => ApiClient(
        cliente: MockClient((solicitud) async {
          if (solicitud.url.path == '/health') {
            if (!online) throw http.ClientException('sin red');
            return json({'estado': 'OK'}, 200);
          }
          if (solicitud.url.path == '/sync/solicitudes') {
            final cuerpo = jsonDecode(solicitud.body) as Map<String, dynamic>;
            final lote = (cuerpo['solicitudes'] as List).cast<Map>();
            idsRecibidos.addAll(
              lote.map((e) => e['client_request_id'] as String),
            );
            if (codigoSync != 200) {
              return json({'detail': 'No autorizado'}, codigoSync);
            }
            return json(resultados, 200);
          }
          return json({'detail': 'no encontrado'}, 404);
        }),
      );

  setUp(() {
    online = true;
    idsRecibidos = [];
    codigoSync = 200;
    resultados = [];
  });

  test('sin conexión no envía nada y conserva la propuesta', () async {
    online = false;
    final repo = PropuestaRepository();
    final propuesta = crear(1);
    repo.agregar(propuesta);
    final sync =
        SyncService(apiSimulada(), repo, Conectividad(apiSimulada()));

    final procesadas = await sync.procesarPendientes();

    expect(procesadas, 0);
    expect(idsRecibidos, isEmpty);
    expect(propuesta.estado, EstadoPropuesta.pendiente);
  });

  test('offline → online: sincroniza, queda procesada y avisa', () async {
    online = false;
    final api = apiSimulada();
    final conectividad = Conectividad(api);
    final repo = PropuestaRepository();
    final propuesta = crear(10);
    repo.agregar(propuesta);
    final sync = SyncService(api, repo, conectividad);

    final primeraVuelta = await sync.procesarPendientes();
    expect(primeraVuelta, 0);

    // Vuelve la conexión.
    online = true;
    resultados = [
      {
        'client_request_id': propuesta.clientRequestId,
        'estado': 'PROCESADA',
        'mensaje': 'Solicitud procesada',
        'datos': {'id': 77},
      },
    ];

    final avisadas = <PropuestaLocal>[];
    final segundaVuelta = await sync.procesarPendientes(
      alProcesar: avisadas.add,
    );

    expect(segundaVuelta, 1);
    expect(propuesta.estado, EstadoPropuesta.procesada);
    expect(propuesta.horaId, 77);
    expect(avisadas.single, propuesta);
    expect(idsRecibidos, [propuesta.clientRequestId]);
  });

  test('cupo tomado: conflicto con alternativas y sin horaId', () async {
    final api = apiSimulada();
    final repo = PropuestaRepository();
    final propuesta = crear(11);
    repo.agregar(propuesta);
    final sync = SyncService(api, repo, Conectividad(api));
    resultados = [
      {
        'client_request_id': propuesta.clientRequestId,
        'estado': 'CONFLICTO',
        'mensaje': 'La hora ya fue tomada',
        'alternativas': [
          {'cupo_id': 12, 'fecha': '2026-12-21', 'hora_inicio': '10:00'},
        ],
      },
    ];

    final conflictos = <PropuestaLocal>[];
    final procesadas = await sync.procesarPendientes(
      alConflictuar: conflictos.add,
    );

    expect(procesadas, 1);
    expect(propuesta.estado, EstadoPropuesta.conflicto);
    expect(propuesta.horaId, isNull);
    expect(propuesta.alternativas, hasLength(1));
    expect(conflictos.single.mensaje, 'La hora ya fue tomada');
  });

  test('procesa la cola en orden FIFO', () async {
    final api = apiSimulada();
    final repo = PropuestaRepository();
    final primera = crear(1);
    final segunda = crear(2);
    repo.agregar(primera);
    repo.agregar(segunda);
    final sync = SyncService(api, repo, Conectividad(api));

    resultados = [
      {
        'client_request_id': primera.clientRequestId,
        'estado': 'PROCESADA',
        'datos': {'id': 1},
      },
    ];
    await sync.procesarPendientes();
    resultados = [
      {
        'client_request_id': segunda.clientRequestId,
        'estado': 'PROCESADA',
        'datos': {'id': 2},
      },
    ];
    await sync.procesarPendientes();

    expect(idsRecibidos, [
      primera.clientRequestId,
      segunda.clientRequestId,
    ]);
    expect(repo.totalPendientes, 0);
  });

  test('un 401 detiene la cola y deja las siguientes pendientes', () async {
    final api = apiSimulada();
    final repo = PropuestaRepository();
    final primera = crear(1);
    final segunda = crear(2);
    repo.agregar(primera);
    repo.agregar(segunda);
    final sync = SyncService(api, repo, Conectividad(api));
    codigoSync = 401;

    await sync.procesarPendientes();

    expect(primera.estado, EstadoPropuesta.error);
    expect(segunda.estado, EstadoPropuesta.pendiente);
    expect(idsRecibidos, [primera.clientRequestId]);
  });

  test('un error 5xx programa un reintento con espera creciente', () async {
    final api = apiSimulada();
    final repo = PropuestaRepository();
    final propuesta = crear(3);
    repo.agregar(propuesta);
    final sync = SyncService(api, repo, Conectividad(api));
    codigoSync = 503;

    await sync.procesarPendientes();

    expect(propuesta.estado, EstadoPropuesta.error);
    expect(propuesta.intentos, 1);
    expect(propuesta.proximoIntento, isNotNull);
    // Antes de la hora de reintento no se vuelve a enviar.
    expect(repo.listasParaReintentar(), isEmpty);

    // Simula que ya pasó la espera y que la API se recuperó.
    propuesta.proximoIntento = DateTime.now().subtract(
      const Duration(seconds: 1),
    );
    codigoSync = 200;
    resultados = [
      {
        'client_request_id': propuesta.clientRequestId,
        'estado': 'PROCESADA',
        'datos': {'id': 30},
      },
    ];

    final procesadas = await sync.procesarPendientes();

    expect(procesadas, 1);
    expect(propuesta.estado, EstadoPropuesta.procesada);
    expect(propuesta.intentos, 0);
    expect(propuesta.proximoIntento, isNull);
  });
}
