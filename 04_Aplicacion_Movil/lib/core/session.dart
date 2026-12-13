import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'almacen_seguro.dart';
import 'api_client.dart';

/// Sesión autenticada contra la API (JWT + perfil del usuario).
///
/// El token y el perfil se guardan cifrados con [AlmacenSeguro]. Al iniciar la
/// app se restauran y se valida el token con `GET /auth/me`; si no hay red se
/// conserva el token y el último perfil conocido para poder operar offline.
class Session extends ChangeNotifier {
  Session(this._api, {this.almacen});

  static const _claveToken = 'mediapp_jwt';
  static const _clavePerfil = 'mediapp_perfil';

  final ApiClient _api;
  /// Almacén de secretos; puede ser nulo en pruebas.
  final AlmacenSeguro? almacen;
  String? _token;
  String? _rol;
  Map<String, dynamic>? _usuario;

  bool get autenticado => _token != null;
  String? get rol => _rol;
  Map<String, dynamic>? get usuario => _usuario;

  String get nombreCompleto {
    final u = _usuario;
    if (u == null) return '';
    return '${u['nombres'] ?? ''} ${u['apellidos'] ?? ''}'.trim();
  }

  Future<void> iniciarSesion({
    required String rut,
    required String password,
  }) async {
    final datos = await _api.login(rut: rut, password: password);
    final token = datos['access_token'] as String?;
    if (token == null || token.isEmpty) {
      throw ApiException(0, 'La API no devolvió un token válido');
    }

    _api.token = token;
    try {
      _usuario = await _api.me();
    } catch (_) {
      _api.token = null;
      rethrow;
    }
    _token = token;
    _rol = datos['rol'] as String?;
    await _guardar(token, _usuario);
    notifyListeners();
  }

  /// Restaura la sesión guardada y valida el token con la API.
  ///
  /// - Token válido: sesión activa con el perfil actualizado.
  /// - Token rechazado (401/403): se borra del almacén y se pide login.
  /// - Sin conexión: se mantiene el token y el perfil cacheado para operar
  ///   offline; las llamadas a la API fallarán de forma controlada.
  Future<void> restaurar() async {
    final almacen = this.almacen;
    if (almacen == null) return;

    String? token;
    Map<String, dynamic>? perfil;
    try {
      token = await almacen.leer(_claveToken);
      final perfilCrudo = await almacen.leer(_clavePerfil);
      if (perfilCrudo != null && perfilCrudo.isNotEmpty) {
        final datos = jsonDecode(perfilCrudo);
        if (datos is Map) perfil = Map<String, dynamic>.from(datos);
      }
    } catch (_) {
      return;
    }
    if (token == null || token.isEmpty) return;

    _api.token = token;
    try {
      final actual = await _api.me();
      _usuario = actual;
      _rol = actual['rol'] as String?;
      _token = token;
      await _guardar(token, actual);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _api.token = null;
        await _borrar();
        return;
      }
      // Error transitorio (sin red, timeout, 5xx): seguimos offline.
      _usuario = perfil;
      _rol = perfil?['rol'] as String?;
      _token = token;
    } catch (_) {
      _usuario = perfil;
      _rol = perfil?['rol'] as String?;
      _token = token;
    }
    notifyListeners();
  }

  void cerrarSesion() {
    _token = null;
    _rol = null;
    _usuario = null;
    _api.token = null;
    notifyListeners();
    // El borrado del almacén no bloquea la UI; si falla, el token ya no está
    // en memoria y se invalida en el siguiente arranque con `GET /auth/me`.
    _borrar();
  }

  Future<void> _guardar(String token, Map<String, dynamic>? perfil) async {
    final almacen = this.almacen;
    if (almacen == null) return;
    try {
      await almacen.escribir(_claveToken, token);
      if (perfil != null) {
        await almacen.escribir(_clavePerfil, jsonEncode(perfil));
      }
    } catch (_) {
      // Almacenamiento no disponible: la sesión sigue solo en memoria.
    }
  }

  Future<void> _borrar() async {
    final almacen = this.almacen;
    if (almacen == null) return;
    try {
      await almacen.eliminar(_claveToken);
      await almacen.eliminar(_clavePerfil);
    } catch (_) {
      // Nada que hacer: no se registra información sensible.
    }
  }
}
