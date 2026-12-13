import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mediapp_mobile/core/api_client.dart';
import 'package:mediapp_mobile/core/session.dart';

import 'almacen_memoria.dart';

Map<String, dynamic> perfilDemo() => {
      'id': 2,
      'rut': '11111111-1',
      'nombres': 'Ana',
      'apellidos': 'Pérez',
      'celular': '+56911111111',
      'email': null,
      'rol': 'PACIENTE',
      'inscripcion_vigente': true,
      'activo': true,
      'created_at': '2026-01-01T00:00:00Z',
    };

http.Response json(Object? cuerpo, int codigo) => http.Response(
      jsonEncode(cuerpo),
      codigo,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  group('Session.restaurar', () {
    test('restaura token y perfil cuando la API responde', () async {
      final almacen = AlmacenSeguroMemoria();
      almacen.datos['mediapp_jwt'] = 'token-viejo';

      final api = ApiClient(
        cliente: MockClient((solicitud) async {
          expect(solicitud.url.path, '/auth/me');
          expect(solicitud.headers['Authorization'], 'Bearer token-viejo');
          return json(perfilDemo(), 200);
        }),
      );
      final sesion = Session(api, almacen: almacen);

      await sesion.restaurar();

      expect(sesion.autenticado, isTrue);
      expect(sesion.nombreCompleto, 'Ana Pérez');
      expect(sesion.rol, 'PACIENTE');
      // El perfil queda cacheado para el siguiente arranque.
      expect(almacen.datos['mediapp_perfil'], contains('Ana'));
    });

    test('borra el token cuando la API lo rechaza con 401', () async {
      final almacen = AlmacenSeguroMemoria();
      almacen.datos['mediapp_jwt'] = 'token-invalido';

      final api = ApiClient(
        cliente: MockClient((_) async => json({'detail': 'No autorizado'}, 401)),
      );
      final sesion = Session(api, almacen: almacen);

      await sesion.restaurar();

      expect(sesion.autenticado, isFalse);
      expect(almacen.datos.containsKey('mediapp_jwt'), isFalse);
    });

    test('sin red conserva token y perfil cacheado', () async {
      final almacen = AlmacenSeguroMemoria();
      almacen.datos['mediapp_jwt'] = 'token-vigente';
      almacen.datos['mediapp_perfil'] = jsonEncode(perfilDemo());

      final api = ApiClient(
        cliente: MockClient((_) async {
          throw http.ClientException('sin red');
        }),
      );
      final sesion = Session(api, almacen: almacen);

      await sesion.restaurar();

      expect(sesion.autenticado, isTrue);
      expect(sesion.nombreCompleto, 'Ana Pérez');
      expect(sesion.rol, 'PACIENTE');
      expect(almacen.datos['mediapp_jwt'], 'token-vigente');
    });

    test('sin token guardado no hay sesión', () async {
      final almacen = AlmacenSeguroMemoria();
      final api = ApiClient(
        cliente: MockClient((_) async => json(perfilDemo(), 200)),
      );
      final sesion = Session(api, almacen: almacen);

      await sesion.restaurar();

      expect(sesion.autenticado, isFalse);
    });
  });

  group('Session.iniciarSesion / cerrarSesion', () {
    test('guarda el token cifrado y lo elimina al cerrar sesión', () async {
      final almacen = AlmacenSeguroMemoria();
      final api = ApiClient(
        cliente: MockClient((solicitud) async {
          if (solicitud.url.path == '/auth/login') {
            return json(
              {
                'access_token': 'token-nuevo',
                'token_type': 'bearer',
                'rol': 'PACIENTE',
              },
              200,
            );
          }
          if (solicitud.url.path == '/auth/me') return json(perfilDemo(), 200);
          return json({'detail': 'no encontrado'}, 404);
        }),
      );
      final sesion = Session(api, almacen: almacen);

      await sesion.iniciarSesion(rut: '11111111-1', password: 'paciente123');

      expect(sesion.autenticado, isTrue);
      expect(almacen.datos['mediapp_jwt'], 'token-nuevo');

      sesion.cerrarSesion();
      expect(sesion.autenticado, isFalse);
      // El borrado es asíncrono; se espera un ciclo del event loop.
      await Future<void>.delayed(Duration.zero);
      expect(almacen.datos.containsKey('mediapp_jwt'), isFalse);
    });
  });
}
