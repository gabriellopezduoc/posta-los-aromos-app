import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/api_client.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key, required this.api, required this.horaId});

  final ApiClient api;
  final int horaId;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _codigo = TextEditingController();
  Map<String, dynamic>? _estado;
  bool _cargando = true;
  bool _confirmando = false;
  bool _reenviando = false;
  String? _error;
  String _aviso = '';
  Timer? _reloj;
  Duration _restante = Duration.zero;

  @override
  void initState() {
    super.initState();
    _cargar();
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_calcularRestante);
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _codigo.dispose();
    super.dispose();
  }

  void _calcularRestante() {
    final expira = _estado?['expira_en'];
    if (expira is! String || expira.isEmpty) {
      _restante = Duration.zero;
      return;
    }
    final fecha = DateTime.tryParse(expira.endsWith('Z') ? expira : '${expira}Z');
    if (fecha == null) {
      _restante = Duration.zero;
      return;
    }
    final diferencia = fecha.difference(DateTime.now().toUtc());
    _restante = diferencia.isNegative ? Duration.zero : diferencia;
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final estado = await widget.api.estadoOtp(widget.horaId);
      if (!mounted) return;
      setState(() {
        _estado = estado;
        _calcularRestante();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _confirmar() async {
    final codigo = _codigo.text.trim();
    if (codigo.length < 4) {
      setState(() => _error = 'Ingresa el código de 6 dígitos');
      return;
    }
    setState(() {
      _confirmando = true;
      _error = null;
    });
    try {
      final hora = await widget.api.confirmarCodigo(widget.horaId, codigo);
      if (!mounted) return;
      setState(() {
        _estado = {...?_estado, 'estado': hora['estado']};
      });
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.check_circle_outline),
          title: const Text('Hora confirmada'),
          content: const Text(
            'Tu hora quedó reservada y confirmada. Te esperamos en la posta.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Listo'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      await _cargar();
    } finally {
      if (mounted) setState(() => _confirmando = false);
    }
  }

  Future<void> _reenviar() async {
    setState(() {
      _reenviando = true;
      _error = null;
      _aviso = '';
    });
    try {
      final respuesta = await widget.api.reenviarCodigo(widget.horaId);
      if (!mounted) return;
      setState(() => _aviso = (respuesta['mensaje'] as String?) ?? 'Código reenviado');
      await _cargar();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _reenviando = false);
    }
  }

  String get _canalTexto => switch (_estado?['canal']) {
        'EMAIL' => 'correo electrónico',
        'SMS' => 'SMS',
        'AMBOS' => 'correo electrónico y SMS',
        _ => 'correo o SMS',
      };

  String get _contador {
    final total = _restante.inSeconds;
    if (total <= 0) return '00:00';
    final minutos = (total ~/ 60).toString().padLeft(2, '0');
    final segundos = (total % 60).toString().padLeft(2, '0');
    return '$minutos:$segundos';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final estado = _estado?['estado'] as String?;
    final vencida = estado == 'PROPUESTA_VENCIDA';
    final confirmada = estado == 'CONFIRMADA';

    return Scaffold(
      appBar: AppBar(title: const Text('Verificar código')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Icon(
                  vencida ? Icons.timer_off_outlined : Icons.mark_email_read_outlined,
                  size: 56,
                  color: vencida ? tema.colorScheme.error : tema.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  confirmada
                      ? 'Hora confirmada'
                      : 'Propuesta de cita – pendiente de verificación',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  (_estado?['mensaje'] as String?) ??
                      'Ingresa el código que enviamos a tu $_canalTexto.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodyMedium,
                ),
                const SizedBox(height: 20),
                if (!vencida && !confirmada)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _Dato(
                            etiqueta: 'Código vigente',
                            valor: _contador,
                            icono: Icons.timer_outlined,
                          ),
                          _Dato(
                            etiqueta: 'Intentos',
                            valor: '${_estado?['intentos_restantes'] ?? 0}',
                            icono: Icons.password_outlined,
                          ),
                          _Dato(
                            etiqueta: 'Reenvíos',
                            valor: '${_estado?['reenvios_restantes'] ?? 0}',
                            icono: Icons.refresh_outlined,
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (!confirmada)
                  TextField(
                    controller: _codigo,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    maxLength: 6,
                    enabled: !vencida,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: tema.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Código de 6 dígitos',
                      counterText: '',
                      prefixIcon: const Icon(Icons.pin_outlined),
                      enabled: !vencida,
                    ),
                    onSubmitted: (_) => _confirmar(),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: tema.colorScheme.error),
                  ),
                ],
                if (_aviso.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _aviso,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: tema.colorScheme.primary),
                  ),
                ],
                const SizedBox(height: 16),
                if (!vencida && !confirmada) ...[
                  FilledButton.icon(
                    onPressed: _confirmando ? null : _confirmar,
                    icon: _confirmando
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_outlined),
                    label: Text(
                      _confirmando ? 'Confirmando…' : 'Confirmar hora',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed:
                        _reenviando || (_estado?['reenvios_restantes'] == 0)
                            ? null
                            : _reenviar,
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      _reenviando ? 'Reenviando…' : 'Reenviar código',
                    ),
                  ),
                ],
                if (vencida) ...[
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Volver y agendar otra hora'),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Vigencia de 10 minutos, 3 intentos y hasta 2 reenvíos.',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({
    required this.etiqueta,
    required this.valor,
    required this.icono,
  });

  final String etiqueta;
  final String valor;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      children: [
        Icon(icono, color: tema.colorScheme.primary),
        const SizedBox(height: 4),
        Text(
          valor,
          style: tema.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          etiqueta,
          style: tema.textTheme.bodySmall?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
