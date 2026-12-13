import 'package:material_ui/material_ui.dart';

enum RespuestaOffline { entendido, propuesta, reintentar }

const Key modalOfflineKey = Key('modal-offline-bloqueante');

/// Modal bloqueante exigido por CA-04.5 / CA-04B.4.
///
/// No se cierra tocando fuera ni con el botón Atrás: solo con una de sus
/// tres acciones.
Future<RespuestaOffline?> mostrarModalOffline(
  BuildContext context, {
  required int propuestasPendientes,
}) {
  return showGeneralDialog<RespuestaOffline>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Aviso de conexión',
    barrierColor: Colors.black.withValues(alpha: 0.85),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, _, _) => _ModalOffline(
      propuestasPendientes: propuestasPendientes,
    ),
    transitionBuilder: (context, animacion, _, hijo) => FadeTransition(
      opacity: animacion,
      child: hijo,
    ),
  );
}

class _ModalOffline extends StatelessWidget {
  const _ModalOffline({required this.propuestasPendientes});

  final int propuestasPendientes;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PopScope(
      key: modalOfflineKey,
      canPop: false,
      child: Material(
        color: Colors.black.withValues(alpha: 0.92),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 56,
                          color: tema.colorScheme.error,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Sin conexión a Internet',
                          textAlign: TextAlign.center,
                          style: tema.textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Ojo: esta es una propuesta de cita; aún NO está '
                          'reservada. Cuando conectes a Internet verificaremos '
                          'si el cupo está libre',
                          textAlign: TextAlign.center,
                          style: tema.textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: tema.colorScheme.errorContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Propuesta de cita – pendiente de verificación',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.labelLarge?.copyWith(
                              color: tema.colorScheme.onErrorContainer,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (propuestasPendientes > 0) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Tienes $propuestasPendientes propuesta(s) '
                            'esperando verificación.',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pop(RespuestaOffline.reintentar),
                          icon: const Icon(Icons.refresh),
                          label: const Text('Intentar de nuevo'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => Navigator.of(context)
                              .pop(RespuestaOffline.propuesta),
                          icon: const Icon(Icons.cloud_upload_outlined),
                          label: const Text('Continuar como propuesta'),
                        ),
                        const SizedBox(height: 4),
                        TextButton(
                          onPressed: () => Navigator.of(context)
                              .pop(RespuestaOffline.entendido),
                          child: const Text('Entendido'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
