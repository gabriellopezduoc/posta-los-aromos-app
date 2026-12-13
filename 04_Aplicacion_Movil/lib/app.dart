import 'package:material_ui/material_ui.dart';

import 'core/almacen_seguro.dart';
import 'core/api_client.dart';
import 'core/conectividad.dart';
import 'core/propuestas.dart';
import 'core/propuestas_almacen.dart';
import 'core/session.dart';
import 'core/sync_service.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_screen.dart';

class MediappApp extends StatefulWidget {
  const MediappApp({super.key});

  @override
  State<MediappApp> createState() => _MediappAppState();
}

class _MediappAppState extends State<MediappApp> {
  final ApiClient _api = ApiClient();
  final AlmacenSeguro _almacen = AlmacenSeguroNativo();
  late final Session _sesion = Session(_api, almacen: _almacen);
  late final Conectividad _conectividad = Conectividad(_api);
  late final PropuestaRepository _propuestas = PropuestaRepository(
    almacen: AlmacenPropuestasSeguro(_almacen),
  );
  late final SyncService _sync = SyncService(_api, _propuestas, _conectividad);
  bool _iniciando = true;

  @override
  void initState() {
    super.initState();
    _conectividad.iniciar();
    _restaurar();
  }

  Future<void> _restaurar() async {
    await _sesion.restaurar();
    await _propuestas.cargar();
    if (mounted) setState(() => _iniciando = false);
  }

  @override
  void dispose() {
    _conectividad.dispose();
    _sesion.dispose();
    _propuestas.dispose();
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MediApp Los Aromos',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D32),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7F9F7),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: _iniciando
          ? const _PantallaInicio()
          : AnimatedBuilder(
              animation: _sesion,
              builder: (context, _) {
                if (!_sesion.autenticado) {
                  return LoginScreen(api: _api, sesion: _sesion);
                }
                return HomeScreen(
                  api: _api,
                  sesion: _sesion,
                  conectividad: _conectividad,
                  propuestas: _propuestas,
                  sync: _sync,
                );
              },
            ),
    );
  }
}

class _PantallaInicio extends StatelessWidget {
  const _PantallaInicio();

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: tema.colorScheme.primaryContainer,
              child: Icon(
                Icons.medical_services_outlined,
                size: 40,
                color: tema.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'MediApp Los Aromos',
              style: tema.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              'Restaurando sesión…',
              style: tema.textTheme.bodySmall?.copyWith(
                color: tema.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
