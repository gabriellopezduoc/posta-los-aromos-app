import 'package:material_ui/material_ui.dart';

import '../../core/propuestas.dart';

/// Bandeja de propuestas guardadas sin conexión (cola FIFO).
class PropuestasTab extends StatelessWidget {
  const PropuestasTab({
    super.key,
    required this.propuestas,
    required this.onSincronizar,
    required this.onAbrirOtp,
    this.onReservarAlternativa,
  });

  final PropuestaRepository propuestas;
  final Future<void> Function() onSincronizar;
  final Future<void> Function(int horaId) onAbrirOtp;

  /// P2-1: inicia una reserva nueva al tocar una alternativa de conflicto.
  final Future<void> Function(Map<String, dynamic> alternativa)?
      onReservarAlternativa;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: propuestas,
      builder: (context, _) {
        final items = propuestas.items;
        if (items.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.cloud_done_outlined, size: 48),
                  SizedBox(height: 12),
                  Text(
                    'No tienes propuestas pendientes.',
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Cuando reserves sin conexión, la propuesta aparecerá aquí '
                    'hasta que la API verifique el cupo.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${propuestas.totalPendientes} propuesta(s) por verificar',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: propuestas.totalPendientes == 0
                        ? null
                        : () => onSincronizar(),
                    icon: const Icon(Icons.sync),
                    label: const Text('Sincronizar'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, indice) {
                  final propuesta = items[indice];
                  final tema = Theme.of(context);
                  final confirmada =
                      propuesta.estado == EstadoPropuesta.procesada;
                  final conflicto =
                      propuesta.estado == EstadoPropuesta.conflicto;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                conflicto
                                    ? Icons.event_busy_outlined
                                    : confirmada
                                        ? Icons.check_circle_outline
                                        : Icons.cloud_queue,
                                color: conflicto
                                    ? tema.colorScheme.error
                                    : confirmada
                                        ? tema.colorScheme.primary
                                        : const Color(0xFF8A5A00),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  propuesta.referencia,
                                  style: tema.textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(propuesta.estadoTexto),
                          if (propuesta.mensaje != null &&
                              propuesta.mensaje!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              propuesta.mensaje!,
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: tema.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          if (propuesta.alternativas.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Alternativas disponibles:',
                              style: tema.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Toca una alternativa para iniciar una reserva nueva.',
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: tema.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 4),
                            ...propuesta.alternativas.map(
                              (a) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.schedule),
                                title: Text(
                                  '${fechaCorta(a['fecha']?.toString())} · '
                                  '${a['hora_inicio'] ?? ''}',
                                ),
                                subtitle: Text('Cupo #${a['cupo_id'] ?? ''}'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: onReservarAlternativa == null
                                    ? null
                                    : () => onReservarAlternativa!(a),
                              ),
                            ),
                          ],
                          if (confirmada && propuesta.horaId != null) ...[
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: () =>
                                  onAbrirOtp(propuesta.horaId!),
                              icon: const Icon(Icons.pin_outlined),
                              label: const Text('Ingresar código'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
