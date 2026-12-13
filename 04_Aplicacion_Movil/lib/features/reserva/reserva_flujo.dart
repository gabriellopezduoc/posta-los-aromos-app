import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/conectividad.dart';
import '../../core/propuestas.dart';
import '../otp/otp_screen.dart';
import 'conflicto_dialog.dart';
import 'offline_modal.dart';

/// Resultado de un intento de reserva.
enum ResultadoReserva {
  /// La API creó la hora y se abrió la pantalla del código (PENDIENTE_OTP).
  pendienteVerificacion,

  /// Sin conexión: la solicitud quedó en la cola como propuesta.
  propuestaGuardada,

  /// El cupo se ocupó y el usuario no eligió una alternativa.
  conflicto,

  /// El usuario canceló o cerró el aviso.
  cancelada,

  /// Error de la API distinto de un conflicto.
  error,
}

/// Máximo de reservas encadenadas al elegir alternativas o reintentar.
///
/// Evita un bucle si el cupo alternativo también se ocupa mientras el usuario
/// elige, o si la red no vuelve.
const int _maxEncadenadas = 3;

/// Flujo de reserva compartido por la agenda, el aviso de conflicto y la
/// bandeja de propuestas (P2-1).
///
/// Aplica las mismas reglas en todos los puntos de entrada:
/// - sin conexión solo se guarda una **propuesta**, nunca una reserva;
/// - con conexión se pide el motivo y se abre la pantalla OTP;
/// - si el cupo ya fue tomado, las alternativas inician una reserva nueva.
Future<ResultadoReserva> iniciarReserva(
  BuildContext context, {
  required ApiClient api,
  required Conectividad conectividad,
  required PropuestaRepository propuestas,
  required int cupoId,
  required String fecha,
  required String horaInicio,
  String? motivoPrevio,
  int encadenadas = 0,
}) async {
  final online = await conectividad.verificar();
  if (!context.mounted) return ResultadoReserva.cancelada;

  if (!online) {
    final respuesta = await mostrarModalOffline(
      context,
      propuestasPendientes: propuestas.totalPendientes,
    );
    if (!context.mounted || respuesta == null) {
      return ResultadoReserva.cancelada;
    }
    switch (respuesta) {
      case RespuestaOffline.entendido:
        return ResultadoReserva.cancelada;
      case RespuestaOffline.reintentar:
        if (encadenadas >= _maxEncadenadas) {
          return ResultadoReserva.cancelada;
        }
        return iniciarReserva(
          context,
          api: api,
          conectividad: conectividad,
          propuestas: propuestas,
          cupoId: cupoId,
          fecha: fecha,
          horaInicio: horaInicio,
          motivoPrevio: motivoPrevio,
          encadenadas: encadenadas + 1,
        );
      case RespuestaOffline.propuesta:
        await propuestas.agregar(
          PropuestaLocal(
            clientRequestId: nuevoClientRequestId(),
            cupoId: cupoId,
            motivo: motivoPrevio ??
                'Consulta general (propuesta sin conexión)',
            fecha: fecha,
            horaInicio: horaInicio,
          ),
        );
        if (!context.mounted) return ResultadoReserva.propuestaGuardada;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Propuesta guardada. Se verificará cuando vuelvas a conectarte.',
            ),
          ),
        );
        return ResultadoReserva.propuestaGuardada;
    }
  }

  final motivo = motivoPrevio ?? await _pedirMotivo(context);
  if (!context.mounted || motivo == null || motivo.isEmpty) {
    return ResultadoReserva.cancelada;
  }

  try {
    final hora = await api.reservar(
      cupoId: cupoId,
      motivo: motivo,
      clientRequestId: nuevoClientRequestId(),
    );
    if (!context.mounted) return ResultadoReserva.pendienteVerificacion;
    final horaId = hora['id'] as int;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpScreen(api: api, horaId: horaId),
      ),
    );
    return ResultadoReserva.pendienteVerificacion;
  } on ApiException catch (e) {
    if (!context.mounted) return ResultadoReserva.error;
    if (e.statusCode != 409) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      return ResultadoReserva.error;
    }

    final elegida = await mostrarConflicto(
      context,
      mensaje: e.message,
      detalle: e.detalle,
    );
    if (!context.mounted) return ResultadoReserva.conflicto;
    if (elegida == null || encadenadas >= _maxEncadenadas) {
      return ResultadoReserva.conflicto;
    }
    return _reservarAlternativa(
      context,
      alternativa: elegida,
      api: api,
      conectividad: conectividad,
      propuestas: propuestas,
      motivoPrevio: motivo,
      encadenadas: encadenadas + 1,
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo completar la reserva.')),
      );
    }
    return ResultadoReserva.error;
  }
}

/// Inicia una reserva nueva a partir de un cupo alternativo (P2-1).
///
/// La alternativa viene de `POST /sync/solicitudes` o de un `409` de `POST
/// /citas`; solo se necesitan `cupo_id`, `fecha` y `hora_inicio`.
Future<ResultadoReserva> _reservarAlternativa(
  BuildContext context, {
  required Map<String, dynamic> alternativa,
  required ApiClient api,
  required Conectividad conectividad,
  required PropuestaRepository propuestas,
  String? motivoPrevio,
  int encadenadas = 0,
}) async {
  final cupoId = alternativa['cupo_id'];
  if (cupoId is! num) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La alternativa no tiene un cupo válido.'),
        ),
      );
    }
    return ResultadoReserva.error;
  }
  return iniciarReserva(
    context,
    api: api,
    conectividad: conectividad,
    propuestas: propuestas,
    cupoId: cupoId.toInt(),
    fecha: '${alternativa['fecha'] ?? ''}',
    horaInicio: '${alternativa['hora_inicio'] ?? ''}',
    motivoPrevio: motivoPrevio,
    encadenadas: encadenadas,
  );
}

/// Reserva un cupo alternativo elegido fuera de la agenda (conflicto de
/// sincronización o bandeja de propuestas).
Future<ResultadoReserva> reservarAlternativa(
  BuildContext context, {
  required Map<String, dynamic> alternativa,
  required ApiClient api,
  required Conectividad conectividad,
  required PropuestaRepository propuestas,
}) {
  return _reservarAlternativa(
    context,
    alternativa: alternativa,
    api: api,
    conectividad: conectividad,
    propuestas: propuestas,
  );
}

Future<String?> _pedirMotivo(BuildContext context) async {
  final controlador = TextEditingController();
  final motivo = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Motivo de la consulta'),
      content: TextField(
        controller: controlador,
        autofocus: true,
        maxLength: 120,
        decoration: const InputDecoration(
          hintText: 'Ej: control de presión arterial',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controlador.text.trim()),
          child: const Text('Reservar'),
        ),
      ],
    ),
  );
  controlador.dispose();
  if (motivo == null || motivo.isEmpty) return null;
  if (motivo.length < 3) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El motivo debe tener al menos 3 caracteres'),
        ),
      );
    }
    return null;
  }
  return motivo;
}
