import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/conectividad.dart';
import '../../core/propuestas.dart';
import '../../core/session.dart';
import '../../core/sync_service.dart';
import '../agenda/agenda_tab.dart';
import '../citas/mis_citas_tab.dart';
import '../otp/otp_screen.dart';
import '../info/info_tab.dart';
import '../propuestas/propuestas_tab.dart';
import '../reportes/reportes_tab.dart';
import '../reserva/conflicto_dialog.dart';
import '../seguimiento/seguimiento_tab.dart';
import '../reserva/reserva_flujo.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.api,
    required this.sesion,
    required this.conectividad,
    required this.propuestas,
    required this.sync,
  });

  final ApiClient api;
  final Session sesion;
  final Conectividad conectividad;
  final PropuestaRepository propuestas;
  final SyncService sync;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _indice = 0;
  late bool _estabaOnline = widget.conectividad.online;
  bool _sincronizando = false;
  Timer? _reintentos;

  @override
  void initState() {
    super.initState();
    widget.conectividad.addListener(_alCambiarConexion);
    // Revisa la cola cada 20 s para respetar la espera creciente de reintentos.
    _reintentos = Timer.periodic(const Duration(seconds: 20), (_) {
      if (widget.conectividad.online &&
          widget.propuestas.totalPendientes > 0) {
        _sincronizar(silencioso: true);
      }
    });
    // Al restaurar la sesión puede haber propuestas guardadas: intentamos
    // sincronizarlas apenas la pantalla está lista.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.conectividad.online && widget.propuestas.totalPendientes > 0) {
        _sincronizar(silencioso: true);
      }
    });
  }

  @override
  void dispose() {
    _reintentos?.cancel();
    widget.conectividad.removeListener(_alCambiarConexion);
    super.dispose();
  }

  void _alCambiarConexion() {
    final ahora = widget.conectividad.online;
    if (ahora && !_estabaOnline && widget.propuestas.totalPendientes > 0) {
      _sincronizar(silencioso: true);
    }
    _estabaOnline = ahora;
  }

  Future<void> _sincronizar({bool silencioso = false}) async {
    if (_sincronizando) return;
    _sincronizando = true;
    try {
      final procesadas = await widget.sync.procesarPendientes();
      if (!mounted) return;
      if (procesadas > 0 && !silencioso) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$procesadas propuesta(s) sincronizada(s)')),
        );
      }

      final conflictos = widget.propuestas.items
          .where((p) =>
              p.estado == EstadoPropuesta.conflicto &&
              !p.avisoConflictoMostrado)
          .toList();
      for (final conflicto in conflictos) {
        conflicto.avisoConflictoMostrado = true;
        widget.propuestas.actualizar(conflicto);
        final elegida = await mostrarConflicto(
          context,
          mensaje: conflicto.mensaje ?? '',
          alternativas: conflicto.alternativas,
        );
        if (!mounted) return;
        // P2-1: si el usuario elige una alternativa, inicia una reserva nueva
        // con las mismas reglas que la agenda (motivo + OTP o propuesta).
        if (elegida != null) {
          await _reservarAlternativa(elegida);
          if (!mounted) return;
        }
      }

      final listas = widget.propuestas.items
          .where((p) =>
              p.estado == EstadoPropuesta.procesada &&
              p.horaId != null &&
              !p.avisoVerificacionMostrado)
          .toList();
      if (listas.isEmpty) return;
      final propuesta = listas.first;
      propuesta.avisoVerificacionMostrado = true;
      widget.propuestas.actualizar(propuesta);
      final ir = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined),
          title: const Text('Propuesta verificada'),
          content: Text(
            'El cupo estaba libre. Enviamos un código a tu correo o SMS para '
            'confirmar la hora (${propuesta.referencia}).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Después'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Ingresar código'),
            ),
          ],
        ),
      );
      if (!mounted || ir != true || propuesta.horaId == null) return;
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => OtpScreen(api: widget.api, horaId: propuesta.horaId!),
        ),
      );
    } finally {
      _sincronizando = false;
    }
  }

  /// P2-1: inicia una reserva nueva desde una alternativa de conflicto,
  /// con las mismas reglas que la agenda (motivo + OTP o propuesta offline).
  Future<void> _reservarAlternativa(Map<String, dynamic> alternativa) async {
    await reservarAlternativa(
      context,
      alternativa: alternativa,
      api: widget.api,
      conectividad: widget.conectividad,
      propuestas: widget.propuestas,
    );
  }

  Future<void> _abrirOtp(int horaId) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpScreen(api: widget.api, horaId: horaId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MediApp Los Aromos'),
        actions: [
          AnimatedBuilder(
            animation: widget.conectividad,
            builder: (context, _) => IconButton(
              tooltip: widget.conectividad.online
                  ? 'Conectado a Internet'
                  : 'Sin conexión a Internet',
              onPressed: () => widget.conectividad.verificar(),
              icon: Icon(
                widget.conectividad.online
                    ? Icons.wifi
                    : Icons.wifi_off_rounded,
                color: widget.conectividad.online
                    ? null
                    : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Cuenta',
            onSelected: (valor) {
              if (valor == 'salir') widget.sesion.cerrarSesion();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Text(
                  widget.sesion.nombreCompleto.isEmpty
                      ? 'Mi cuenta'
                      : widget.sesion.nombreCompleto,
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'salir',
                child: ListTile(
                  leading: Icon(Icons.logout),
                  contentPadding: EdgeInsets.zero,
                  title: Text('Cerrar sesión'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _BannerConexion(
            conectividad: widget.conectividad,
            propuestas: widget.propuestas,
            onSincronizar: _sincronizar,
          ),
          Expanded(
            child: IndexedStack(
              index: _indice,
              children: [
                AgendaTab(
                  api: widget.api,
                  conectividad: widget.conectividad,
                  propuestas: widget.propuestas,
                ),
                MisCitasTab(api: widget.api, onAbrirOtp: _abrirOtp),
                PropuestasTab(
                  propuestas: widget.propuestas,
                  onSincronizar: _sincronizar,
                  onAbrirOtp: _abrirOtp,
                  onReservarAlternativa: _reservarAlternativa,
                ),
                SeguimientoTab(
                  api: widget.api,
                  esPersonal: widget.sesion.rol == 'SALUD' ||
                      widget.sesion.rol == 'ADMIN',
                ),
                InfoTab(api: widget.api),
                ReportesTab(
                  api: widget.api,
                  esPersonal: widget.sesion.rol == 'SALUD' ||
                      widget.sesion.rol == 'ADMIN',
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: (indice) => setState(() => _indice = indice),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Agenda',
          ),
          const NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'Mis horas',
          ),
          NavigationDestination(
            icon: AnimatedBuilder(
              animation: widget.propuestas,
              builder: (context, _) => Badge(
                isLabelVisible: widget.propuestas.totalPendientes > 0,
                label: Text('${widget.propuestas.totalPendientes}'),
                child: const Icon(Icons.cloud_upload_outlined),
              ),
            ),
            selectedIcon: const Icon(Icons.cloud_upload),
            label: 'Propuestas',
          ),
          const NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            selectedIcon: Icon(Icons.monitor_heart),
            label: 'Seguimiento',
          ),
          const NavigationDestination(
            icon: Icon(Icons.info_outline),
            selectedIcon: Icon(Icons.info),
            label: 'Información',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Reportes',
          ),
        ],
      ),
    );
  }
}

class _BannerConexion extends StatelessWidget {
  const _BannerConexion({
    required this.conectividad,
    required this.propuestas,
    required this.onSincronizar,
  });

  final Conectividad conectividad;
  final PropuestaRepository propuestas;
  final VoidCallback onSincronizar;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([conectividad, propuestas]),
      builder: (context, _) {
        final pendientes = propuestas.totalPendientes;
        if (conectividad.online && pendientes == 0) {
          return const SizedBox.shrink();
        }
        final sinConexion = !conectividad.online;
        final color = sinConexion ? const Color(0xFFB3261E) : const Color(0xFF8A5A00);
        final texto = sinConexion
            ? 'Sin conexión · $pendientes propuesta(s) pendiente(s)'
            : '$pendientes propuesta(s) pendiente(s) de verificación';
        return Material(
          color: color,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(
              children: [
                Icon(
                  sinConexion ? Icons.wifi_off_rounded : Icons.cloud_queue,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    texto,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                TextButton(
                  onPressed: onSincronizar,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: Text(sinConexion ? 'Reintentar' : 'Sincronizar'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
