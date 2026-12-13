import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/propuestas.dart';

/// HU-10: reporte de asistencia por profesional (JSON en pantalla, CSV y PDF
/// descargables). Solo personal de salud (SALUD/ADMIN); la API valida el rol.
///
/// La asistencia global se compara contra la línea base del 33 % del
/// proyecto (T-10.4). El PDF lo genera el backend (`/reportes/asistencia.pdf`);
/// en la app se verifica la descarga y se muestra su tamaño.
class ReportesTab extends StatefulWidget {
  const ReportesTab({
    super.key,
    required this.api,
    this.esPersonal = false,
  });

  final ApiClient api;

  /// true si el rol de la sesión es SALUD o ADMIN.
  final bool esPersonal;

  @override
  State<ReportesTab> createState() => _ReportesTabState();
}

class _ReportesTabState extends State<ReportesTab> {
  static const double _lineaBase = 33.0;

  List<Map<String, dynamic>> _filas = const [];
  bool _cargando = true;
  String? _error;
  DateTime? _desde;
  DateTime? _hasta;
  bool _descargandoPdf = false;

  @override
  void initState() {
    super.initState();
    if (widget.esPersonal) _cargar();
  }

  String? _textoFecha(DateTime? fecha) {
    if (fecha == null) return null;
    final mes = fecha.month.toString().padLeft(2, '0');
    final dia = fecha.day.toString().padLeft(2, '0');
    return '${fecha.year}-$mes-$dia';
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final filas = await widget.api.reporteAsistencia(
        fechaDesde: _textoFecha(_desde),
        fechaHasta: _textoFecha(_hasta),
      );
      if (!mounted) return;
      setState(() => _filas = filas);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _elegirFecha(bool esDesde) async {
    final ahora = DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: (esDesde ? _desde : _hasta) ?? ahora,
      firstDate: DateTime(ahora.year - 2),
      lastDate: ahora.add(const Duration(days: 365)),
      helpText: esDesde ? 'Fecha desde' : 'Fecha hasta',
    );
    if (elegida == null || !mounted) return;
    setState(() => esDesde ? _desde = elegida : _hasta = elegida);
    await _cargar();
  }

  void _limpiarRango() {
    if (_desde == null && _hasta == null) return;
    setState(() {
      _desde = null;
      _hasta = null;
    });
    _cargar();
  }

  double get _asistenciaGlobal {
    var total = 0;
    var atendidas = 0;
    for (final fila in _filas) {
      total += (fila['total'] as num?)?.toInt() ?? 0;
      atendidas += (fila['atendidas'] as num?)?.toInt() ?? 0;
    }
    return total == 0 ? 0 : atendidas * 100 / total;
  }

  Future<void> _verCsv() async {
    try {
      final csv = await widget.api.reporteAsistenciaCsv(
        fechaDesde: _textoFecha(_desde),
        fechaHasta: _textoFecha(_hasta),
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Reporte en CSV'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(child: SelectableText(csv)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _descargarPdf() async {
    setState(() => _descargandoPdf = true);
    try {
      final bytes = await widget.api.reporteAsistenciaPdf(
        fechaDesde: _textoFecha(_desde),
        fechaHasta: _textoFecha(_hasta),
      );
      if (!mounted) return;
      final kb = (bytes.length / 1024).toStringAsFixed(1);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.picture_as_pdf_outlined),
          title: const Text('PDF generado'),
          content: Text(
            'El reporte en PDF se generó correctamente ($kb KB). '
            'Puedes descargarlo en el navegador desde '
            '${widget.api.baseUrl}/reportes/asistencia.pdf',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _descargandoPdf = false);
    }
  }

  Widget _botonFecha(String etiqueta, DateTime? valor, VoidCallback alTocar) {
    return OutlinedButton.icon(
      onPressed: alTocar,
      icon: const Icon(Icons.calendar_month_outlined),
      label: Text(
        valor == null ? etiqueta : fechaCorta(_textoFecha(valor)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.esPersonal) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 48),
              SizedBox(height: 12),
              Text(
                'Los reportes están disponibles solo para el personal '
                'de salud y administración.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_cargando && _filas.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final global = _asistenciaGlobal;
    final sobreBase = global >= _lineaBase;

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _botonFecha(
                'Desde (sin fecha)',
                _desde,
                () => _elegirFecha(true),
              ),
              _botonFecha(
                'Hasta (sin fecha)',
                _hasta,
                () => _elegirFecha(false),
              ),
              if (_desde != null || _hasta != null)
                TextButton.icon(
                  onPressed: _limpiarRango,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: const Text('Limpiar rango'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Asistencia global: ${global.toStringAsFixed(1)}%',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (global / 100).clamp(0, 1).toDouble(),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sobreBase
                        ? 'Sobre la línea base del proyecto (33%).'
                        : 'Bajo la línea base del proyecto (33%).',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: _verCsv,
                icon: const Icon(Icons.table_view_outlined),
                label: const Text('Ver CSV'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _descargandoPdf ? null : _descargarPdf,
                icon: _descargandoPdf
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined),
                label: Text(_descargandoPdf ? 'Generando…' : 'Generar PDF'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_filas.isEmpty && !_cargando)
            const Text(
              'Sin datos de asistencia en el rango seleccionado.',
              style: TextStyle(color: Colors.black54),
            )
          else
            for (final fila in _filas)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.medical_services_outlined),
                  ),
                  title: Text('${fila['profesional'] ?? 'Profesional'}'),
                  subtitle: Text(
                    'Reservadas: ${fila['reservadas'] ?? 0} · '
                    'Atendidas: ${fila['atendidas'] ?? 0} · '
                    'Canceladas: ${fila['canceladas'] ?? 0} · '
                    'Inasistencias: ${fila['inasistencias'] ?? 0} · '
                    'Total: ${fila['total'] ?? 0}',
                  ),
                  trailing: Text(
                    '${(fila['porcentaje_asistencia'] as num?)?.toStringAsFixed(1) ?? '0.0'}%',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
