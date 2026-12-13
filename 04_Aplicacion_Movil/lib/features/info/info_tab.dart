import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';

/// HU-11: información pública de la posta, rondas médicas y emergencias.
///
/// Consume los endpoints públicos `/info/*` de la API; si uno falla (por
/// ejemplo, sin ficha de posta sembrada), las demás secciones se muestran
/// igual y esa sección indica el problema.
class InfoTab extends StatefulWidget {
  const InfoTab({super.key, required this.api});

  final ApiClient api;

  @override
  State<InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<InfoTab> {
  Map<String, dynamic>? _posta;
  List<Map<String, dynamic>> _rondas = const [];
  List<Map<String, dynamic>> _emergencias = const [];
  bool _cargando = true;
  String? _errorPosta;

  static const _dias = {
    1: 'Lunes',
    2: 'Martes',
    3: 'Miércoles',
    4: 'Jueves',
    5: 'Viernes',
    6: 'Sábado',
    7: 'Domingo',
  };

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    // Cada sección carga por su cuenta: un 404 en /info/posta no debe
    // tumbar las rondas ni los contactos de emergencia.
    final resultados = await Future.wait<Object?>([
      _seguro(widget.api.infoPosta()),
      _seguro(widget.api.rondas()),
      _seguro(widget.api.emergencias()),
    ]);
    if (!mounted) return;
    setState(() {
      _posta = resultados[0] as Map<String, dynamic>?;
      _rondas = (resultados[1] as List<Map<String, dynamic>>?) ?? const [];
      _emergencias =
          (resultados[2] as List<Map<String, dynamic>>?) ?? const [];
      _errorPosta = resultados[0] == null ? 'Información no disponible' : null;
      _cargando = false;
    });
  }

  Future<Object?> _seguro(Future<Object?> futuro) async {
    try {
      return await futuro;
    } catch (_) {
      return null;
    }
  }

  Widget _seccion(String titulo, IconData icono, Widget contenido) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icono),
                const SizedBox(width: 8),
                Text(
                  titulo,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            contenido,
          ],
        ),
      ),
    );
  }

  Widget _dato(String etiqueta, Object? valor) {
    if (valor == null || '$valor'.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text('$etiqueta: $valor'),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) {
      return const Center(child: CircularProgressIndicator());
    }

    final posta = _posta;
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _seccion(
            'Posta Rural Los Aromos',
            Icons.local_hospital_outlined,
            posta == null
                ? Text(_errorPosta ?? 'Información no disponible')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${posta['nombre'] ?? 'Posta rural'}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      _dato('Dirección', posta['direccion']),
                      _dato('Teléfono', posta['telefono']),
                      _dato('Correo', posta['email']),
                      _dato('Horario', posta['horario']),
                      _dato('Descripción', posta['descripcion']),
                    ],
                  ),
          ),
          _seccion(
            'Rondas médicas',
            Icons.route_outlined,
            _rondas.isEmpty
                ? const Text('No hay rondas programadas.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final r in _rondas)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.calendar_month_outlined),
                          title: Text('${r['nombre'] ?? 'Ronda médica'}'),
                          subtitle: Text(
                            [
                              if (_dias[r['dia_semana']] != null)
                                _dias[r['dia_semana']],
                              if (r['hora_inicio'] != null)
                                '${r['hora_inicio']} - ${r['hora_fin'] ?? ''}',
                              if (r['comuna'] != null) r['comuna'],
                              if (r['sector'] != null) r['sector'],
                            ].whereType<String>().join(' · '),
                          ),
                        ),
                    ],
                  ),
          ),
          _seccion(
            'Contactos de emergencia',
            Icons.emergency_outlined,
            _emergencias.isEmpty
                ? const Text('Sin contactos de emergencia registrados.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final c in _emergencias)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.call_outlined),
                          title: Text('${c['nombre'] ?? 'Emergencia'}'),
                          subtitle: Text(
                            [
                              if (c['telefono'] != null) '${c['telefono']}',
                              if (c['descripcion'] != null)
                                '${c['descripcion']}',
                            ].join(' · '),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
