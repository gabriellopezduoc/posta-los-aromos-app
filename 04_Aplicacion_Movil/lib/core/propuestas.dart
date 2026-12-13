import 'dart:math';

import 'package:flutter/foundation.dart';

enum EstadoPropuesta { pendiente, enviando, procesada, conflicto, error }

String nuevoClientRequestId() {
  final aleatorio = Random.secure();
  final bytes = List<int>.generate(16, (_) => aleatorio.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Solicitud guardada sin conexión. Nunca se rotula como "hora reservada".
class PropuestaLocal {
  PropuestaLocal({
    required this.clientRequestId,
    required this.cupoId,
    required this.motivo,
    required this.fecha,
    required this.horaInicio,
    DateTime? creadaEn,
  }) : creadaEn = creadaEn ?? DateTime.now();

  final String clientRequestId;
  final int cupoId;
  final String motivo;
  final String fecha;
  final String horaInicio;
  final DateTime creadaEn;

  EstadoPropuesta estado = EstadoPropuesta.pendiente;
  int? horaId;
  String? mensaje;
  List<Map<String, dynamic>> alternativas = const [];

  /// Evita repetir el aviso al usuario en cada sincronización.
  bool avisoConflictoMostrado = false;
  bool avisoVerificacionMostrado = false;

  /// Reintentos automáticos con espera creciente ante errores transitorios.
  int intentos = 0;
  DateTime? proximoIntento;

  String get referencia =>
      'Cupo #$cupoId · ${fechaCorta(fecha)} $horaInicio';

  String get estadoTexto => switch (estado) {
        EstadoPropuesta.pendiente => 'Propuesta de cita – pendiente de sincronizar',
        EstadoPropuesta.enviando => 'Enviando…',
        EstadoPropuesta.procesada =>
          'Propuesta de cita – pendiente de verificación',
        EstadoPropuesta.conflicto => 'La hora ya fue tomada',
        EstadoPropuesta.error => 'Error al sincronizar',
      };

  Map<String, dynamic> toJson() => {
        'client_request_id': clientRequestId,
        'cupo_id': cupoId,
        'motivo': motivo,
        'fecha': fecha,
        'hora_inicio': horaInicio,
        'creada_en': creadaEn.toUtc().toIso8601String(),
        'estado': estado.name,
        'hora_id': horaId,
        'mensaje': mensaje,
        'alternativas': alternativas,
        'aviso_conflicto_mostrado': avisoConflictoMostrado,
        'aviso_verificacion_mostrado': avisoVerificacionMostrado,
        'intentos': intentos,
        'proximo_intento': proximoIntento?.toUtc().toIso8601String(),
      };

  factory PropuestaLocal.fromJson(Map<String, dynamic> json) {
    final propuesta = PropuestaLocal(
      clientRequestId: json['client_request_id'] as String,
      cupoId: json['cupo_id'] as int,
      motivo: (json['motivo'] as String?) ?? '',
      fecha: (json['fecha'] as String?) ?? '',
      horaInicio: (json['hora_inicio'] as String?) ?? '',
      creadaEn: DateTime.tryParse((json['creada_en'] as String?) ?? '') ??
          DateTime.now(),
    );
    propuesta.estado = _estadoDesde(json['estado'] as String?);
    propuesta.horaId = json['hora_id'] as int?;
    propuesta.mensaje = json['mensaje'] as String?;
    final alternativas = json['alternativas'];
    if (alternativas is List) {
      propuesta.alternativas = alternativas
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    propuesta.avisoConflictoMostrado =
        json['aviso_conflicto_mostrado'] == true;
    propuesta.avisoVerificacionMostrado =
        json['aviso_verificacion_mostrado'] == true;
    propuesta.intentos = (json['intentos'] as int?) ?? 0;
    propuesta.proximoIntento =
        DateTime.tryParse((json['proximo_intento'] as String?) ?? '');
    return propuesta;
  }
}

EstadoPropuesta _estadoDesde(String? valor) {
  for (final estado in EstadoPropuesta.values) {
    if (estado.name == valor) return estado;
  }
  return EstadoPropuesta.pendiente;
}

String fechaCorta(String? iso) {
  if (iso == null || iso.isEmpty) return 'Sin fecha';
  final partes = iso.split('-');
  if (partes.length != 3) return iso;
  return '${partes[2]}/${partes[1]}/${partes[0]}';
}

/// Persistencia de la cola de propuestas.
///
/// La implementación por defecto usa almacenamiento cifrado
/// (`AlmacenPropuestasSeguro`). En móvil puede sustituirse por SQLCipher sin
/// cambiar la interfaz ni la UI.
abstract class PropuestaAlmacen {
  Future<List<PropuestaLocal>> cargar();
  Future<void> guardar(List<PropuestaLocal> items);
}

/// Cola FIFO de propuestas.
///
/// Mantiene el orden de llegada y persiste cada cambio. Si no hay almacén
/// configurado (tests) la cola funciona solo en memoria.
class PropuestaRepository extends ChangeNotifier {
  PropuestaRepository({this.almacen});

  /// Persistencia de la cola; puede ser nula en pruebas.
  final PropuestaAlmacen? almacen;
  final List<PropuestaLocal> _items = [];
  Future<void> _colaEscritura = Future<void>.value();

  List<PropuestaLocal> get items => List.unmodifiable(_items);

  List<PropuestaLocal> get pendientes => _items
      .where((p) =>
          p.estado == EstadoPropuesta.pendiente ||
          p.estado == EstadoPropuesta.error)
      .toList();

  int get totalPendientes => pendientes.length;

  /// Pendientes cuyo momento de reintento ya pasó (cola FIFO).
  List<PropuestaLocal> listasParaReintentar({DateTime? ahora}) {
    final referencia = ahora ?? DateTime.now();
    return pendientes
        .where((p) =>
            p.proximoIntento == null ||
            !p.proximoIntento!.isAfter(referencia))
        .toList();
  }

  /// Recupera la cola guardada. Las propuestas que quedaron `enviando` al
  /// cerrar la app vuelven a `pendiente` para reintentarse.
  Future<void> cargar() async {
    final almacen = this.almacen;
    if (almacen == null) return;
    try {
      final guardadas = await almacen.cargar();
      if (guardadas.isEmpty) return;
      for (final propuesta in guardadas) {
        if (propuesta.estado == EstadoPropuesta.enviando) {
          propuesta.estado = EstadoPropuesta.pendiente;
        }
      }
      _items
        ..clear()
        ..addAll(guardadas);
      notifyListeners();
    } catch (_) {
      // Almacén ilegible: se arranca con la cola vacía y sin romper la app.
    }
  }

  Future<void> agregar(PropuestaLocal propuesta) async {
    _items.add(propuesta);
    notifyListeners();
    // Espera la escritura para no perder la propuesta si la app se cierra
    // justo después de guardarla.
    await _guardarAhora();
  }

  void actualizar(
    PropuestaLocal propuesta, {
    EstadoPropuesta? estado,
    int? horaId,
    String? mensaje,
    List<Map<String, dynamic>>? alternativas,
  }) {
    if (estado != null) propuesta.estado = estado;
    if (horaId != null) propuesta.horaId = horaId;
    if (mensaje != null) propuesta.mensaje = mensaje;
    if (alternativas != null) propuesta.alternativas = alternativas;
    _persistir();
    notifyListeners();
  }

  void limpiar() {
    _items.clear();
    _persistir();
    notifyListeners();
  }

  void _persistir() {
    final almacen = this.almacen;
    if (almacen == null) return;
    // Serializa las escrituras para que la última instantánea guardada sea la
    // más reciente (evita que un `enviando` viejo pise un `procesada`).
    final instantanea = List.of(_items);
    _colaEscritura = _colaEscritura
        .catchError((Object _) {})
        .then((_) => almacen.guardar(instantanea))
        .catchError((Object _) {
      // La cola sigue en memoria aunque el almacenamiento falle.
    });
  }

  Future<void> _guardarAhora() async {
    final almacen = this.almacen;
    if (almacen == null) return;
    final instantanea = List.of(_items);
    _colaEscritura = _colaEscritura
        .catchError((Object _) {})
        .then((_) => almacen.guardar(instantanea))
        .catchError((Object _) {
      // La cola sigue en memoria aunque el almacenamiento falle.
    });
    await _colaEscritura;
  }
}
