import 'package:flutter_test/flutter_test.dart';
import 'package:mediapp_mobile/core/api_client.dart';

/// Prueba de contrato contra la API real. Se omite por defecto para no
/// depender de la red en CI:
///
///   flutter test test/api_contrato_test.dart --dart-define=API_E2E=true
const bool _ejecutar = bool.fromEnvironment('API_E2E');

void main() {
  const base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
  final api = ApiClient(baseUrl: base);

  test('health responde OK', () async {
    expect(await api.health(), isTrue);
  }, skip: !_ejecutar);

  test('login del paciente demo y perfil', () async {
    final sesion = await api.login(
      rut: '11111111-1',
      password: 'paciente123',
    );
    final token = sesion['access_token'] as String;
    expect(token, isNotEmpty);
    expect(sesion['rol'], 'PACIENTE');

    api.token = token;
    final perfil = await api.me();
    expect(perfil['rut'], '11111111-1');
    expect(perfil['nombres'], isNotEmpty);
  }, skip: !_ejecutar);

  test('catálogos y horas del paciente respetan el contrato', () async {
    final sesion = await api.login(
      rut: '11111111-1',
      password: 'paciente123',
    );
    api.token = sesion['access_token'] as String;

    final profesionales = await api.profesionales();
    expect(profesionales, isNotEmpty);
    expect(profesionales.first.keys, containsAll(['id', 'nombre']));

    final cupos = await api.cupos();
    for (final cupo in cupos) {
      expect(
        cupo.keys,
        containsAll([
          'id',
          'profesional_id',
          'fecha',
          'hora_inicio',
          'hora_fin',
          'estado',
        ]),
      );
    }

    final citas = await api.misCitas();
    for (final cita in citas) {
      expect(cita.keys, containsAll(['id', 'paciente_id', 'estado', 'motivo']));
    }

    api.dispose();
  }, skip: !_ejecutar);
}
