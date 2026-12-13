import 'package:flutter_test/flutter_test.dart';
import 'package:mediapp_mobile/core/propuestas.dart';
import 'package:mediapp_mobile/core/propuestas_almacen.dart';

import 'almacen_memoria.dart';

PropuestaLocal crear(int cupoId) => PropuestaLocal(
      clientRequestId: nuevoClientRequestId(),
      cupoId: cupoId,
      motivo: 'Consulta $cupoId',
      fecha: '2026-12-20',
      horaInicio: '09:30',
    );

void main() {
  group('AlmacenPropuestasSeguro', () {
    test('la cola sobrevive al reinicio y mantiene el orden FIFO', () async {
      final almacen = AlmacenSeguroMemoria();
      final repo = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      await repo.agregar(crear(1));
      await repo.agregar(crear(2));
      await repo.agregar(crear(3));

      // Simula cerrar y abrir la app: nueva instancia, mismo almacén.
      final repositorioReiniciado = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      await repositorioReiniciado.cargar();

      expect(
        repositorioReiniciado.pendientes.map((p) => p.cupoId),
        [1, 2, 3],
      );
    });

    test('una propuesta "enviando" vuelve a pendiente al reiniciar', () async {
      final almacen = AlmacenSeguroMemoria();
      final repo = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      final propuesta = crear(5);
      await repo.agregar(propuesta);
      repo.actualizar(propuesta, estado: EstadoPropuesta.enviando);
      // La actualización se persiste de forma asíncrona.
      await Future<void>.delayed(Duration.zero);

      final repositorioReiniciado = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      await repositorioReiniciado.cargar();

      expect(repositorioReiniciado.items.single.estado, EstadoPropuesta.pendiente);
    });

    test('persiste conflicto, alternativas y avisos mostrados', () async {
      final almacen = AlmacenSeguroMemoria();
      final repo = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      final propuesta = crear(7);
      await repo.agregar(propuesta);
      repo.actualizar(
        propuesta,
        estado: EstadoPropuesta.conflicto,
        mensaje: 'La hora ya fue tomada',
        alternativas: [
          {'cupo_id': 8, 'fecha': '2026-12-21', 'hora_inicio': '10:00'},
        ],
      );
      propuesta.avisoConflictoMostrado = true;
      repo.actualizar(propuesta);
      await Future<void>.delayed(Duration.zero);

      final repositorioReiniciado = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );
      await repositorioReiniciado.cargar();

      final recuperada = repositorioReiniciado.items.single;
      expect(recuperada.estado, EstadoPropuesta.conflicto);
      expect(recuperada.mensaje, 'La hora ya fue tomada');
      expect(recuperada.alternativas, hasLength(1));
      expect(recuperada.alternativas.first['cupo_id'], 8);
      expect(recuperada.avisoConflictoMostrado, isTrue);
    });

    test('un JSON inválido no rompe el arranque', () async {
      final almacen = AlmacenSeguroMemoria();
      almacen.datos['mediapp_propuestas_v1'] = 'no-es-json';
      final repo = PropuestaRepository(
        almacen: AlmacenPropuestasSeguro(almacen),
      );

      await repo.cargar();

      expect(repo.items, isEmpty);
    });
  });
}
