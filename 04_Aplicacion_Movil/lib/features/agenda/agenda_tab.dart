import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/conectividad.dart';
import '../../core/propuestas.dart';
import '../reserva/reserva_flujo.dart';

class AgendaTab extends StatefulWidget {
  const AgendaTab({
    super.key,
    required this.api,
    required this.conectividad,
    required this.propuestas,
  });

  final ApiClient api;
  final Conectividad conectividad;
  final PropuestaRepository propuestas;

  @override
  State<AgendaTab> createState() => _AgendaTabState();
}

class _AgendaTabState extends State<AgendaTab> {
  List<Map<String, dynamic>> _cupos = const [];
  Map<int, String> _profesionales = const {};
  List<Map<String, dynamic>> _especialidades = const [];
  bool _cargando = true;
  String? _error;
  int? _creando;

  // P2-2: filtros de agenda (null = sin filtro).
  DateTime? _fechaFiltro;
  int? _especialidadId;

  String? get _fechaFiltroTexto {
    final f = _fechaFiltro;
    if (f == null) return null;
    final mes = f.month.toString().padLeft(2, '0');
    final dia = f.day.toString().padLeft(2, '0');
    return '${f.year}-$mes-$dia';
  }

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
        widget.api.cupos(
          fecha: _fechaFiltroTexto,
          especialidadId: _especialidadId,
        ),
        widget.api.profesionales(),
        widget.api.especialidades(),
      ]);
      if (!mounted) return;
      final profesionales = {
        for (final p in resultados[1])
          p['id'] as int: (p['nombre'] as String?) ?? 'Profesional',
      };
      setState(() {
        _cupos = resultados[0];
        _profesionales = profesionales;
        _especialidades = resultados[2];
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _reservar(Map<String, dynamic> cupo) async {
    final cupoId = cupo['id'] as int;
    setState(() => _creando = cupoId);
    final resultado = await iniciarReserva(
      context,
      api: widget.api,
      conectividad: widget.conectividad,
      propuestas: widget.propuestas,
      cupoId: cupoId,
      fecha: '${cupo['fecha'] ?? ''}',
      horaInicio: '${cupo['hora_inicio'] ?? ''}',
    );
    if (!mounted) return;
    setState(() => _creando = null);
    // Cualquier resultado pudo cambiar el cupo (reserva, conflicto o propuesta):
    // recargamos la agenda salvo que el usuario haya cancelado.
    if (resultado != ResultadoReserva.cancelada) {
      await _cargar();
    }
  }

  Future<void> _elegirFecha() async {
    final ahora = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fechaFiltro ?? ahora,
      firstDate: ahora,
      lastDate: ahora.add(const Duration(days: 90)),
      helpText: 'Filtrar por fecha',
    );
    if (elegida == null || !mounted) return;
    setState(() => _fechaFiltro = elegida);
    await _cargar();
  }

  void _limpiarFiltros() {
    if (_fechaFiltro == null && _especialidadId == null) return;
    setState(() {
      _fechaFiltro = null;
      _especialidadId = null;
    });
    _cargar();
  }

  /// Barra de filtros P2-2: fecha y especialidad, visibles sobre la lista.
  Widget _barraFiltros() {
    final hayFiltros = _fechaFiltro != null || _especialidadId != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: _elegirFecha,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              _fechaFiltroTexto == null
                  ? 'Todas las fechas'
                  : fechaCorta(_fechaFiltroTexto),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonFormField<int?>(
              initialValue: _especialidadId,
              decoration: const InputDecoration(
                labelText: 'Especialidad',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Todas'),
                ),
                for (final e in _especialidades)
                  DropdownMenuItem<int?>(
                    value: e['id'] as int,
                    child: Text('${e['nombre'] ?? 'Especialidad'}',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (valor) {
                setState(() => _especialidadId = valor);
                _cargar();
              },
            ),
          ),
          if (hayFiltros)
            IconButton(
              tooltip: 'Limpiar filtros',
              onPressed: _limpiarFiltros,
              icon: const Icon(Icons.filter_alt_off_outlined),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget contenido;
    if (_cargando) {
      contenido = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      contenido = Center(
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
    } else if (_cupos.isEmpty) {
      contenido = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.event_busy_outlined, size: 48),
              const SizedBox(height: 12),
              Text(
                _fechaFiltro != null || _especialidadId != null
                    ? 'No hay cupos con los filtros seleccionados.'
                    : 'No hay cupos disponibles para los próximos días.',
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
    } else {
      contenido = RefreshIndicator(
      onRefresh: _cargar,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _cupos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, indice) {
          final cupo = _cupos[indice];
          final cupoId = cupo['id'] as int;
          final profesional = _profesionales[cupo['profesional_id']] ??
              'Profesional';
          final creando = _creando == cupoId;
          return Card(
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const CircleAvatar(
                child: Icon(Icons.medical_services_outlined),
              ),
              title: Text(fechaCorta(cupo['fecha']?.toString())),
              subtitle: Text(
                '${cupo['hora_inicio']} a ${cupo['hora_fin']} · $profesional',
              ),
              trailing: FilledButton(
                onPressed: creando ? null : () => _reservar(cupo),
                child: creando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Reservar'),
              ),
            ),
          );
        },
      ),
      );
    }

    return Column(
      children: [
        _barraFiltros(),
        Expanded(child: contenido),
      ],
    );
  }
}
