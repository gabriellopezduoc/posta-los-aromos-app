import 'package:material_ui/material_ui.dart';

import '../../core/propuestas.dart';

/// Aviso cuando el cupo ya fue tomado durante la sincronización (CA-05.6).
///
/// Devuelve la alternativa elegida por el usuario o `null` si solo confirmó el
/// aviso. La reserva de esa alternativa la inicia `reserva_flujo.dart`, que
/// aplica las mismas reglas que la agenda (P2-1).
Future<Map<String, dynamic>?> mostrarConflicto(
  BuildContext context, {
  required String mensaje,
  Object? detalle,
  List<Map<String, dynamic>>? alternativas,
}) {
  final lista = alternativas ?? _extraerAlternativas(detalle);
  return showDialog<Map<String, dynamic>>(
    context: context,
    builder: (context) {
      final tema = Theme.of(context);
      return AlertDialog(
        icon: Icon(Icons.event_busy_outlined, color: tema.colorScheme.error),
        title: const Text('La hora ya fue tomada'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(mensaje.isEmpty
                  ? 'Otra persona reservó este cupo mientras estabas sin conexión.'
                  : mensaje),
              if (lista.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  'Cupos alternativos',
                  style: tema.textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Toca un cupo para iniciar una reserva nueva.',
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                ...lista.map((a) => _AlternativaTile(alternativa: a)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      );
    },
  );
}

class _AlternativaTile extends StatelessWidget {
  const _AlternativaTile({required this.alternativa});

  final Map<String, dynamic> alternativa;

  @override
  Widget build(BuildContext context) {
    final cupoId = alternativa['cupo_id'];
    final habilitada = cupoId is num;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        dense: true,
        enabled: habilitada,
        leading: const Icon(Icons.schedule),
        title: Text(
          '${fechaCorta(alternativa['fecha']?.toString())} · '
          '${alternativa['hora_inicio'] ?? ''}',
        ),
        subtitle: Text(
          [
            if (alternativa['profesional'] != null) alternativa['profesional'],
            if (alternativa['especialidad'] != null) alternativa['especialidad'],
            'Cupo #$cupoId',
          ].join(' · '),
        ),
        trailing: habilitada ? const Icon(Icons.chevron_right) : null,
        onTap: habilitada
            ? () => Navigator.of(context).pop(alternativa)
            : null,
      ),
    );
  }
}

List<Map<String, dynamic>> _extraerAlternativas(Object? detalle) {
  if (detalle is Map && detalle['alternativas'] is List) {
    return (detalle['alternativas'] as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }
  return const [];
}
