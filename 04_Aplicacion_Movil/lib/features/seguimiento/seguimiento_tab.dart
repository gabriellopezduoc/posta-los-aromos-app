import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/propuestas.dart';

/// HU-08/HU-09: derivaciones a la red pública y controles periódicos.
///
/// El paciente/cuidador solicita una derivación y consulta su estado
/// (SOLICITADA → CONFIRMADA → ATENDIDA/RECHAZADA según el personal de salud).
/// Solo el personal (SALUD/ADMIN) ve el botón para cambiar el estado; en
/// cualquier caso es la API quien valida el rol y la transición.
class SeguimientoTab extends StatefulWidget {
  const SeguimientoTab({
    super.key,
    required this.api,
    this.esPersonal = false,
  });

  final ApiClient api;

  /// true si el rol de la sesión es SALUD o ADMIN.
  final bool esPersonal;

  @override
  State<SeguimientoTab> createState() => _SeguimientoTabState();
}

class _SeguimientoTabState extends State<SeguimientoTab> {
  List<Map<String, dynamic>> _derivaciones = const [];
  List<Map<String, dynamic>> _controles = const [];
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
      final resultados = await Future.wait([
        widget.api.misDerivaciones(),
        widget.api.misControles(),
      ]);
      if (!mounted) return;
      setState(() {
        _derivaciones = resultados[0];
        _controles = resultados[1];
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  String _estadoDerivacion(String? estado) => switch (estado) {
        'SOLICITADA' => 'Solicitada',
        'CONFIRMADA' => 'Confirmada',
        'ATENDIDA' => 'Atendida',
        'RECHAZADA' => 'Rechazada',
        _ => estado ?? 'Sin estado',
      };

  String? get _hoyTexto {
    final ahora = DateTime.now();
    final mes = ahora.month.toString().padLeft(2, '0');
    final dia = ahora.day.toString().padLeft(2, '0');
    return '${ahora.year}-$mes-$dia';
  }

  Future<void> _nuevaDerivacion() async {
    final centro = TextEditingController();
    final motivo = TextEditingController();
    final datos = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Solicitar derivación'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: centro,
              maxLength: 180,
              decoration: const InputDecoration(
                labelText: 'Centro de destino',
                hintText: 'Ej: Hospital de la comuna',
              ),
            ),
            TextField(
              controller: motivo,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Motivo de la derivación',
                hintText: 'Ej: control con especialista',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop({
              'centro': centro.text.trim(),
              'motivo': motivo.text.trim(),
            }),
            child: const Text('Solicitar'),
          ),
        ],
      ),
    );
    centro.dispose();
    motivo.dispose();
    if (datos == null || !mounted) return;
    if (datos['centro']!.length < 2 || datos['motivo']!.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Completa el centro (mín. 2 caracteres) y el motivo (mín. 3).',
          ),
        ),
      );
      return;
    }
    try {
      await widget.api.crearDerivacion(
        centroDestino: datos['centro']!,
        motivo: datos['motivo']!,
        clientRequestId: nuevoClientRequestId(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Derivación solicitada.')),
      );
      await _cargar();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _nuevoControl() async {
    final tipo = TextEditingController();
    var periodicidad = 90;
    DateTime? fecha;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setEstado) => AlertDialog(
          title: const Text('Nuevo control periódico'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: tipo,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Tipo de control',
                  hintText: 'Ej: Hipertensión',
                ),
              ),
              DropdownButtonFormField<int>(
                initialValue: periodicidad,
                decoration: const InputDecoration(labelText: 'Periodicidad'),
                items: const [
                  DropdownMenuItem(value: 30, child: Text('Cada 30 días')),
                  DropdownMenuItem(value: 90, child: Text('Cada 90 días')),
                  DropdownMenuItem(value: 180, child: Text('Cada 180 días')),
                  DropdownMenuItem(value: 365, child: Text('Cada 365 días')),
                ],
                onChanged: (v) =>
                    setEstado(() => periodicidad = v ?? periodicidad),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final ahora = DateTime.now();
                  final elegida = await showDatePicker(
                    context: context,
                    initialDate: fecha ?? ahora.add(const Duration(days: 30)),
                    firstDate: ahora,
                    lastDate: ahora.add(const Duration(days: 730)),
                    helpText: 'Próxima fecha del control',
                  );
                  if (elegida != null) setEstado(() => fecha = elegida);
                },
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text(
                  fecha == null
                      ? 'Elegir próxima fecha'
                      : 'Próximo: ${fechaCorta(
                          '${fecha!.year}-${fecha!.month.toString().padLeft(2, '0')}-${fecha!.day.toString().padLeft(2, '0')}',
                        )}',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    final tipoTexto = tipo.text.trim();
    final fechaElegida = fecha;
    tipo.dispose();
    if (confirmado != true || !mounted) return;
    if (tipoTexto.length < 2 || fechaElegida == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa el tipo de control y la próxima fecha.'),
        ),
      );
      return;
    }
    try {
      await widget.api.crearControl(
        tipo: tipoTexto,
        periodicidadDias: periodicidad,
        proximaFecha:
            '${fechaElegida.year}-${fechaElegida.month.toString().padLeft(2, '0')}-${fechaElegida.day.toString().padLeft(2, '0')}',
        clientRequestId: nuevoClientRequestId(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Control creado.')),
      );
      await _cargar();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _cambiarEstado(Map<String, dynamic> derivacion) async {
    var estado = 'CONFIRMADA';
    final observaciones = TextEditingController();
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setEstado) => AlertDialog(
          title: const Text('Cambiar estado de la derivación'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: estado,
                decoration: const InputDecoration(labelText: 'Nuevo estado'),
                items: const [
                  DropdownMenuItem(
                      value: 'CONFIRMADA', child: Text('Confirmada')),
                  DropdownMenuItem(
                      value: 'ATENDIDA', child: Text('Atendida')),
                  DropdownMenuItem(
                      value: 'RECHAZADA', child: Text('Rechazada')),
                  DropdownMenuItem(
                      value: 'SOLICITADA', child: Text('Solicitada')),
                ],
                onChanged: (v) => setEstado(() => estado = v ?? estado),
              ),
              TextField(
                controller: observaciones,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Observaciones (opcional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Guardar estado'),
            ),
          ],
        ),
      ),
    );
    final obs = observaciones.text.trim();
    observaciones.dispose();
    if (confirmado != true || !mounted) return;
    try {
      await widget.api.cambiarEstadoDerivacion(
        derivacion['id'] as int,
        estado: estado,
        observaciones: obs.isEmpty ? null : obs,
        clientRequestId: nuevoClientRequestId(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Estado de la derivación actualizado.')),
      );
      await _cargar();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Widget _encabezado(String texto) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text(
          texto,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      );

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

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: _encabezado('Derivaciones')),
              FilledButton.icon(
                onPressed: _nuevaDerivacion,
                icon: const Icon(Icons.send_outlined),
                label: const Text('Nueva derivación'),
              ),
            ],
          ),
          if (_derivaciones.isEmpty)
            const Text(
              'Aún no tienes derivaciones solicitadas.',
              style: TextStyle(color: Colors.black54),
            )
          else
            for (final d in _derivaciones)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.swap_horiz_outlined),
                  ),
                  title: Text('${d['centro_destino'] ?? 'Derivación'}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${d['motivo'] ?? ''}'),
                      const SizedBox(height: 4),
                      Text(
                        'Estado: ${_estadoDerivacion(d['estado'] as String?)}',
                      ),
                      if (d['observaciones'] != null)
                        Text('Observaciones: ${d['observaciones']}'),
                    ],
                  ),
                  trailing: widget.esPersonal
                      ? TextButton(
                          onPressed: () => _cambiarEstado(d),
                          child: const Text('Cambiar estado'),
                        )
                      : null,
                ),
              ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _encabezado('Controles periódicos')),
              OutlinedButton.icon(
                onPressed: _nuevoControl,
                icon: const Icon(Icons.add),
                label: const Text('Nuevo control'),
              ),
            ],
          ),
          if (_controles.isEmpty)
            const Text(
              'No tienes controles periódicos registrados.',
              style: TextStyle(color: Colors.black54),
            )
          else
            for (final c in _controles)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.monitor_heart_outlined),
                  ),
                  title: Text('${c['tipo'] ?? 'Control'}'),
                  subtitle: Text(
                    'Próximo: ${fechaCorta(c['proxima_fecha']?.toString())} · '
                    'cada ${c['periodicidad_dias'] ?? ''} días'
                    '${_hoyTexto != null && c['proxima_fecha'] == _hoyTexto ? ' · ¡vence hoy!' : ''}',
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
