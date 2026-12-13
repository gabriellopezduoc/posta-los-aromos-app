import 'dart:math';

import 'api_client.dart';
import 'conectividad.dart';
import 'propuestas.dart';

/// Procesa la cola FIFO contra `POST /sync/solicitudes`.
///
/// Ante errores transitorios (sin red, timeout, 5xx) programa un reintento con
/// espera creciente y detiene el lote para no insistir en vano. Las propuestas
/// nunca se pierden: quedan en la cola cifrada.
class SyncService {
  SyncService(this._api, this._repo, this._conectividad);

  final ApiClient _api;
  final PropuestaRepository _repo;
  final Conectividad _conectividad;

  Future<int> procesarPendientes({
    void Function(PropuestaLocal)? alProcesar,
    void Function(PropuestaLocal)? alConflictuar,
  }) async {
    if (!await _conectividad.verificar()) return 0;

    var procesadas = 0;
    for (final propuesta in _repo.listasParaReintentar()) {
      _repo.actualizar(propuesta, estado: EstadoPropuesta.enviando);
      try {
        final resultado = await _api.sincronizar([
          {
            'client_request_id': propuesta.clientRequestId,
            'operacion': 'reservar_hora',
            'payload': {
              'motivo': propuesta.motivo,
              'cupo_id': propuesta.cupoId,
            },
          }
        ]);
        if (resultado.isEmpty) {
          _programarReintento(
            propuesta,
            'La API no devolvió resultado. Reintentaremos pronto.',
          );
          continue;
        }

        final fila = resultado.first;
        final estado = fila['estado'] as String?;
        if (estado == 'PROCESADA') {
          final datos = Map<String, dynamic>.from(
            (fila['datos'] as Map?) ?? const {},
          );
          _limpiarReintento(propuesta);
          _repo.actualizar(
            propuesta,
            estado: EstadoPropuesta.procesada,
            horaId: datos['id'] as int?,
            mensaje: fila['mensaje'] as String?,
          );
          alProcesar?.call(propuesta);
          procesadas++;
        } else if (estado == 'CONFLICTO') {
          final alternativas = ((fila['alternativas'] as List?) ?? const [])
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
          _limpiarReintento(propuesta);
          _repo.actualizar(
            propuesta,
            estado: EstadoPropuesta.conflicto,
            mensaje: fila['mensaje'] as String?,
            alternativas: alternativas,
          );
          alConflictuar?.call(propuesta);
          procesadas++;
        } else {
          _repo.actualizar(
            propuesta,
            estado: EstadoPropuesta.error,
            mensaje: fila['mensaje'] as String? ??
                'La API rechazó la solicitud (${estado ?? 'ERROR'})',
          );
        }
      } on ApiException catch (e) {
        final transitorio = e.statusCode == 0 || e.statusCode >= 500;
        if (transitorio) {
          _programarReintento(
            propuesta,
            'No se pudo sincronizar. Reintentaremos automáticamente.',
          );
          break;
        }
        _repo.actualizar(
          propuesta,
          estado: EstadoPropuesta.error,
          mensaje: e.message,
        );
        if (e.statusCode == 401) break;
      } catch (_) {
        _programarReintento(
          propuesta,
          'Sin conexión o error inesperado. Reintentaremos pronto.',
        );
        break;
      }
    }
    return procesadas;
  }

  /// Espera exponencial: 10 s, 20 s, 40 s… con techo de 5 minutos.
  void _programarReintento(PropuestaLocal propuesta, String mensaje) {
    propuesta.intentos += 1;
    final segundos = min(10 * pow(2, propuesta.intentos - 1).toInt(), 300);
    propuesta.proximoIntento =
        DateTime.now().add(Duration(seconds: segundos));
    _repo.actualizar(
      propuesta,
      estado: EstadoPropuesta.error,
      mensaje: mensaje,
    );
  }

  void _limpiarReintento(PropuestaLocal propuesta) {
    propuesta.intentos = 0;
    propuesta.proximoIntento = null;
  }
}
