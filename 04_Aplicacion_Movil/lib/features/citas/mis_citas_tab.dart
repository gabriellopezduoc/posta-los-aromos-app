import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/propuestas.dart';

/// Listado de horas del usuario con acceso al flujo de verificación OTP.
class MisCitasTab extends StatefulWidget {
  const MisCitasTab({
    super.key,
    required this.api,
    required this.onAbrirOtp,
  });

  final ApiClient api;
  final Future<void> Function(int horaId) onAbrirOtp;

  @override
  State<MisCitasTab> createState() => _MisCitasTabState();
}

class _MisCitasTabState extends State<MisCitasTab> {
  List<Map<String, dynamic>> _citas = const [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final citas = await widget.api.misCitas();
      if (!mounted) return;
      setState(() => _citas = citas);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  bool _esActiva(String? estado) =>
      estado == 'CONFIRMADA' ||
      estado == 'RESERVADA' ||
      estado == 'PENDIENTE_OTP';

  /// P2-4: detalle de la cita con acciones de cancelar y reprogramar.
  Future<void> _verDetalle(Map<String, dynamic> cita) async {
    final estado = cita['estado'] as String?;
    final activa = _esActiva(estado);
    final horaId = cita['id'] as int;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${fechaCorta(cita['fecha']?.toString())} · '
          '${cita['hora_inicio'] ?? '--:--'}',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Motivo: ${cita['motivo'] ?? 'Sin motivo'}'),
            const SizedBox(height: 8),
            Text('Estado: ${_estadoTexto(estado)}'),
            if (cita['hora_fin'] != null) ...[
              const SizedBox(height: 8),
              Text('Término: ${cita['hora_fin']}'),
            ],
            if (cita['profesional_id'] != null) ...[
              const SizedBox(height: 8),
              Text('Profesional ID: ${cita['profesional_id']}'),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
          if (activa) ...[
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _reprogramar(cita);
              },
              child: const Text('Reprogramar'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(context).pop();
                await _cancelar(horaId);
              },
              child: const Text('Cancelar hora'),
            ),
          ],
        ],
      ),
    );
  }

  /// Cancela con confirmación; el error REG-03 de la API se muestra tal cual.
  Future<void> _cancelar(int horaId) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar hora'),
        content: const Text(
          'Se liberará el cupo y la hora quedará cancelada. ¿Confirmas?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) return;
    try {
      await widget.api.cancelarCita(
        horaId,
        clientRequestId: nuevoClientRequestId(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hora cancelada.')),
      );
      await _cargar();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  /// Elige un cupo disponible y reprograma; si vuelve a PENDIENTE_OTP,
  /// abre la pantalla de verificación del nuevo código.
  Future<void> _reprogramar(Map<String, dynamic> cita) async {
    final horaId = cita['id'] as int;
    List<Map<String, dynamic>> cupos;
    try {
      cupos = await widget.api.cupos();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      return;
    }
    if (!mounted) return;
    final elegida = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reprogramar hora'),
        content: SizedBox(
          width: 420,
          child: cupos.isEmpty
              ? const Text('No hay cupos disponibles para reprogramar.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final cupo in cupos)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.schedule),
                        title: Text(
                          '${fechaCorta(cupo['fecha']?.toString())} · '
                          '${cupo['hora_inicio'] ?? ''}',
                        ),
                        subtitle: Text('Cupo #${cupo['id']}'),
                        onTap: () => Navigator.of(context).pop(cupo),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Volver'),
          ),
        ],
      ),
    );
    if (elegida == null || !mounted) return;
    try {
      final hora = await widget.api.reprogramarCita(
        horaId,
        cupoId: elegida['id'] as int,
        clientRequestId: nuevoClientRequestId(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hora reprogramada correctamente.')),
      );
      await _cargar();
      if (hora['estado'] == 'PENDIENTE_OTP' && mounted) {
        await widget.onAbrirOtp(horaId);
        if (mounted) await _cargar();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  String _estadoTexto(String? estado) => switch (estado) {
        'PENDIENTE_OTP' => 'Pendiente de verificación',
        'PROPUESTA_VENCIDA' => 'Propuesta vencida',
        'CONFIRMADA' => 'Confirmada',
        'RESERVADA' => 'Reservada',
        'CANCELADA' => 'Cancelada',
        'ATENDIDA' => 'Atendida',
        _ => estado ?? 'Sin estado',
      };

  Color _estadoColor(BuildContext context, String? estado) {
    final tema = Theme.of(context);
    return switch (estado) {
      'CONFIRMADA' || 'RESERVADA' => tema.colorScheme.primary,
      'PENDIENTE_OTP' => const Color(0xFF8A5A00),
      'PROPUESTA_VENCIDA' || 'CANCELADA' => tema.colorScheme.error,
      _ => tema.colorScheme.onSurfaceVariant,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    if (_citas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.event_note_outlined, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Aún no tienes horas agendadas.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _cargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _citas.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, indice) {
          final cita = _citas[indice];
          final estado = cita['estado'] as String?;
          final pendiente = estado == 'PENDIENTE_OTP';
          final horaId = cita['id'] as int;
          return Card(
            child: ListTile(
              onTap: () => _verDetalle(cita),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: CircleAvatar(
                backgroundColor: _estadoColor(context, estado)
                    .withValues(alpha: 0.15),
                child: Icon(
                  pendiente
                      ? Icons.mark_email_unread_outlined
                      : Icons.event_available_outlined,
                  color: _estadoColor(context, estado),
                ),
              ),
              title: Text(
                '${fechaCorta(cita['fecha']?.toString())} · '
                '${cita['hora_inicio'] ?? '--:--'}',
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${cita['motivo'] ?? ''}'),
                  const SizedBox(height: 4),
                  Text(
                    _estadoTexto(estado),
                    style: TextStyle(
                      color: _estadoColor(context, estado),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              trailing: pendiente
                  ? FilledButton(
                      onPressed: () async {
                        await widget.onAbrirOtp(horaId);
                        if (mounted) _cargar();
                      },
                      child: const Text('Verificar'),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }
}
