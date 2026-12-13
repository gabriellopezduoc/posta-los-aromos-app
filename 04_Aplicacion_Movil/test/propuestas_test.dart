import 'package:flutter_test/flutter_test.dart';
import 'package:mediapp_mobile/core/propuestas.dart';

void main() {
  group('nuevoClientRequestId', () {
    test('genera un UUID v4 válido', () {
      final id = nuevoClientRequestId();
      final patron = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-'
        r'[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(patron.hasMatch(id), isTrue, reason: 'ID inesperado: $id');
    });

    test('no repite identificadores', () {
      final ids = List.generate(200, (_) => nuevoClientRequestId());
      expect(ids.toSet().length, ids.length);
    });
  });

  group('PropuestaRepository (cola FIFO)', () {
    PropuestaLocal crear(int cupoId, {DateTime? creadaEn}) => PropuestaLocal(
          clientRequestId: nuevoClientRequestId(),
          cupoId: cupoId,
          motivo: 'Consulta $cupoId',
          fecha: '2026-12-20',
          horaInicio: '09:30',
          creadaEn: creadaEn,
        );

    test('mantiene el orden de llegada en pendientes', () {
      final repo = PropuestaRepository();
      final primera = crear(1);
      final segunda = crear(2);
      final tercera = crear(3);

      repo.agregar(primera);
      repo.agregar(segunda);
      repo.agregar(tercera);

      expect(repo.pendientes.map((p) => p.cupoId), [1, 2, 3]);
      expect(repo.totalPendientes, 3);
    });

    test('una propuesta procesada sale de pendientes', () {
      final repo = PropuestaRepository();
      final primera = crear(1);
      final segunda = crear(2);
      repo.agregar(primera);
      repo.agregar(segunda);

      repo.actualizar(primera, estado: EstadoPropuesta.procesada, horaId: 99);

      expect(repo.totalPendientes, 1);
      expect(repo.pendientes.single.cupoId, 2);
      expect(repo.items.first.estado, EstadoPropuesta.procesada);
      expect(repo.items.first.horaId, 99);
    });

    test('una propuesta con conflicto deja de estar pendiente', () {
      final repo = PropuestaRepository();
      final propuesta = crear(7);
      repo.agregar(propuesta);

      repo.actualizar(
        propuesta,
        estado: EstadoPropuesta.conflicto,
        mensaje: 'La hora ya fue tomada',
        alternativas: [
          {'cupo_id': 8, 'fecha': '2026-12-21', 'hora_inicio': '10:00'},
        ],
      );

      expect(repo.totalPendientes, 0);
      expect(propuesta.estadoTexto, 'La hora ya fue tomada');
      expect(propuesta.alternativas, hasLength(1));
    });

    test('nunca rotula una propuesta como reservada', () {
      final repo = PropuestaRepository();
      final propuesta = crear(5);
      repo.agregar(propuesta);

      expect(propuesta.estadoTexto.toLowerCase(), isNot(contains('reservada')));
      expect(propuesta.estadoTexto, contains('pendiente'));
    });
  });

  group('fechaCorta', () {
    test('convierte ISO a dd/mm/aaaa', () {
      expect(fechaCorta('2026-12-09'), '09/12/2026');
    });

    test('tolera valores vacíos o inválidos', () {
      expect(fechaCorta(null), 'Sin fecha');
      expect(fechaCorta(''), 'Sin fecha');
      expect(fechaCorta('sin-formato'), 'sin-formato');
    });
  });
}
