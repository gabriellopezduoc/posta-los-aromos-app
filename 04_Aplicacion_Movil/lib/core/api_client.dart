import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Error de la API con el mensaje que el backend ya devuelve en `detail`.
class ApiException implements Exception {
  ApiException(this.statusCode, this.message, {this.detalle});

  final int statusCode;
  final String message;
  final Object? detalle;

  @override
  String toString() => message;
}

/// Cliente HTTP único de la app. Toda la información pasa por la API.
class ApiClient {
  ApiClient({String? baseUrl, http.Client? cliente})
      : baseUrl = baseUrl ??
            const String.fromEnvironment(
              'API_BASE_URL',
              defaultValue: 'http://127.0.0.1:8000',
            ),
        _cliente = cliente ?? http.Client();

  final String baseUrl;
  final http.Client _cliente;
  String? _token;

  set token(String? valor) => _token = valor;

  Map<String, String> get _cabeceras => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String camino, [Map<String, String>? query]) {
    final base = Uri.parse(baseUrl);
    final ruta = camino.startsWith('/') ? camino : '/$camino';
    return base.replace(
      path: '${base.path}$ruta',
      queryParameters: (query == null || query.isEmpty) ? null : query,
    );
  }

  Future<Object?> _enviar(
    String metodo,
    String camino, {
    Object? cuerpo,
    Map<String, String>? headers,
    Map<String, String>? query,
  }) async {
    final uri = _uri(camino, query);
    late http.Response respuesta;
    try {
      if (metodo == 'GET') {
        respuesta = await _cliente
            .get(uri, headers: {..._cabeceras, ...?headers})
            .timeout(const Duration(seconds: 12));
      } else if (metodo == 'POST' || metodo == 'PATCH') {
        respuesta = metodo == 'POST'
            ? await _cliente
                .post(
                  uri,
                  headers: {..._cabeceras, ...?headers},
                  body: cuerpo == null ? null : jsonEncode(cuerpo),
                )
                .timeout(const Duration(seconds: 15))
            : await _cliente
                .patch(
                  uri,
                  headers: {..._cabeceras, ...?headers},
                  body: cuerpo == null ? null : jsonEncode(cuerpo),
                )
                .timeout(const Duration(seconds: 15));
      } else {
        throw ArgumentError('Método HTTP no soportado: $metodo');
      }
    } on TimeoutException {
      throw ApiException(0, 'La API tardó demasiado en responder');
    } on http.ClientException {
      throw ApiException(0, 'No se pudo conectar con la API');
    }

    return _procesar(respuesta);
  }

  Object? _procesar(http.Response respuesta) {
    final texto = respuesta.bodyBytes.isEmpty ? '' : utf8.decode(respuesta.bodyBytes);
    Object? datos;
    if (texto.isNotEmpty) {
      try {
        datos = jsonDecode(texto);
      } catch (_) {
        datos = texto;
      }
    }

    if (respuesta.statusCode >= 200 && respuesta.statusCode < 300) {
      return datos;
    }

    String mensaje;
    Object? detalle;
    if (datos is Map && datos['detail'] != null) {
      detalle = datos['detail'];
      if (detalle is String) {
        mensaje = detalle;
      } else if (detalle is Map && detalle['mensaje'] is String) {
        mensaje = detalle['mensaje'] as String;
      } else if (detalle is List) {
        mensaje = detalle
            .map((e) => e is Map ? (e['msg'] ?? e.toString()) : e.toString())
            .join('\n');
      } else {
        mensaje = '$detalle';
      }
    } else {
      mensaje = 'Error ${respuesta.statusCode}';
    }
    throw ApiException(respuesta.statusCode, mensaje, detalle: detalle);
  }

  Future<bool> health() async {
    try {
      final respuesta = await _cliente
          .get(_uri('/health'))
          .timeout(const Duration(seconds: 4));
      return respuesta.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>> login({
    required String rut,
    required String password,
  }) async {
    final datos = await _enviar('POST', '/auth/login', cuerpo: {
      'rut': rut,
      'password': password,
    });
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<Map<String, dynamic>> me() async {
    final datos = await _enviar('GET', '/auth/me');
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<List<Map<String, dynamic>>> cupos({
    String? fecha,
    int? especialidadId,
  }) async {
    final datos = await _enviar(
      'GET',
      '/agenda/cupos',
      query: {
        'solo_disponibles': 'true',
        'fecha': ?fecha,
        if (especialidadId != null)
          'especialidad_id': especialidadId.toString(),
      },
    );
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> especialidades() async {
    final datos = await _enviar('GET', '/agenda/especialidades');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> profesionales() async {
    final datos = await _enviar('GET', '/agenda/profesionales');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>> reservar({
    required int cupoId,
    required String motivo,
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'POST',
      '/citas',
      cuerpo: {
        'motivo': motivo,
        'cupo_id': cupoId,
        'client_request_id': clientRequestId,
      },
      headers: {'Idempotency-Key': clientRequestId},
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<Map<String, dynamic>> estadoOtp(int horaId) async {
    final datos = await _enviar('GET', '/citas/$horaId/estado-otp');
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<Map<String, dynamic>> confirmarCodigo(int horaId, String codigo) async {
    final datos = await _enviar(
      'POST',
      '/citas/$horaId/confirmar-codigo',
      cuerpo: {'codigo': codigo},
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<Map<String, dynamic>> reenviarCodigo(int horaId) async {
    final datos = await _enviar('POST', '/citas/$horaId/reenviar-codigo');
    return Map<String, dynamic>.from(datos as Map);
  }

  /// Cancela una hora (P2-4). Si quedan menos de 2 h, la API responde
  /// REG-03 pidiendo usar el aviso de inasistencia; ese mensaje se propaga.
  Future<Map<String, dynamic>> cancelarCita(
    int horaId, {
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'POST',
      '/citas/$horaId/cancelar',
      headers: {'Idempotency-Key': clientRequestId},
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  /// Reprograma una hora a otro cupo disponible (P2-4).
  Future<Map<String, dynamic>> reprogramarCita(
    int horaId, {
    required int cupoId,
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'POST',
      '/citas/$horaId/reprogramar',
      cuerpo: {'cupo_id': cupoId},
      headers: {'Idempotency-Key': clientRequestId},
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<List<Map<String, dynamic>>> misCitas() async {
    final datos = await _enviar('GET', '/citas/mias');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> sincronizar(
    List<Map<String, dynamic>> solicitudes,
  ) async {
    final datos = await _enviar('POST', '/sync/solicitudes', cuerpo: {
      'solicitudes': solicitudes,
    });
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  // --- Seguimiento clínico (HU-08 derivaciones, HU-09 controles) ---

  Future<List<Map<String, dynamic>>> misDerivaciones() async {
    final datos = await _enviar('GET', '/derivaciones/mias');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>> crearDerivacion({
    required String centroDestino,
    required String motivo,
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'POST',
      '/derivaciones',
      cuerpo: {
        'centro_destino': centroDestino,
        'motivo': motivo,
        'client_request_id': clientRequestId,
      },
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  /// Solo SALUD/ADMIN (la API responde 403 en otro caso).
  Future<Map<String, dynamic>> cambiarEstadoDerivacion(
    int derivacionId, {
    required String estado,
    String? observaciones,
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'PATCH',
      '/derivaciones/$derivacionId/estado',
      cuerpo: {
        'estado': estado,
        if (observaciones != null && observaciones.isNotEmpty)
          'observaciones': observaciones,
        'client_request_id': clientRequestId,
      },
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<List<Map<String, dynamic>>> misControles() async {
    final datos = await _enviar('GET', '/controles');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<Map<String, dynamic>> crearControl({
    required String tipo,
    required int periodicidadDias,
    required String proximaFecha,
    required String clientRequestId,
  }) async {
    final datos = await _enviar(
      'POST',
      '/controles',
      cuerpo: {
        'tipo': tipo,
        'periodicidad_dias': periodicidadDias,
        'proxima_fecha': proximaFecha,
        'client_request_id': clientRequestId,
      },
    );
    return Map<String, dynamic>.from(datos as Map);
  }

  // --- Información pública (HU-11) ---

  Future<Map<String, dynamic>> infoPosta() async {
    final datos = await _enviar('GET', '/info/posta');
    return Map<String, dynamic>.from(datos as Map);
  }

  Future<List<Map<String, dynamic>>> rondas() async {
    final datos = await _enviar('GET', '/info/rondas');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<List<Map<String, dynamic>>> emergencias() async {
    final datos = await _enviar('GET', '/info/emergencias');
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  // --- Reportes (HU-10; solo SALUD/ADMIN) ---

  Map<String, String> _queryRango(String? desde, String? hasta) => {
        if (desde != null && desde.isNotEmpty) 'fecha_desde': desde,
        if (hasta != null && hasta.isNotEmpty) 'fecha_hasta': hasta,
      };

  Future<List<Map<String, dynamic>>> reporteAsistencia({
    String? fechaDesde,
    String? fechaHasta,
  }) async {
    final datos = await _enviar(
      'GET',
      '/reportes/asistencia',
      query: _queryRango(fechaDesde, fechaHasta),
    );
    return (datos as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<String> reporteAsistenciaCsv({
    String? fechaDesde,
    String? fechaHasta,
  }) async {
    final datos = await _enviar(
      'GET',
      '/reportes/asistencia',
      query: {
        ..._queryRango(fechaDesde, fechaHasta),
        'formato': 'csv',
      },
    );
    return datos as String;
  }

  /// Descarga el PDF (HU-10/T-10.3) como bytes; no pasa por `_procesar`
  /// porque el cuerpo no es texto UTF-8.
  Future<List<int>> reporteAsistenciaPdf({
    String? fechaDesde,
    String? fechaHasta,
  }) async {
    final uri = _uri(
      '/reportes/asistencia.pdf',
      _queryRango(fechaDesde, fechaHasta),
    );
    http.Response respuesta;
    try {
      respuesta = await _cliente
          .get(uri, headers: _cabeceras)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException(0, 'La API tardó demasiado en responder');
    } on http.ClientException {
      throw ApiException(0, 'No se pudo conectar con la API');
    }
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      _procesar(respuesta); // siempre lanza ApiException con el detalle
    }
    return respuesta.bodyBytes;
  }

  void dispose() => _cliente.close();
}
