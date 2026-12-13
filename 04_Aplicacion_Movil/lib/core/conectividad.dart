import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';

/// Estado de conexión real: no basta con tener Wi-Fi, se consulta `/health`.
class Conectividad extends ChangeNotifier {
  Conectividad(this._api);

  final ApiClient _api;
  StreamSubscription<List<ConnectivityResult>>? _suscripcion;
  bool _online = true;
  bool _verificando = false;

  bool get online => _online;
  bool get verificando => _verificando;

  void iniciar() {
    _suscripcion = Connectivity().onConnectivityChanged.listen((resultados) {
      final hayRed = resultados.any((r) => r != ConnectivityResult.none);
      if (hayRed) {
        verificar();
      } else {
        _fijar(false);
      }
    });
    verificar();
  }

  Future<bool> verificar() async {
    if (_verificando) return _online;
    _verificando = true;
    notifyListeners();
    bool disponible;
    try {
      disponible = await _api.health();
    } catch (_) {
      disponible = false;
    }
    _verificando = false;
    _fijar(disponible);
    return disponible;
  }

  void _fijar(bool valor) {
    _online = valor;
    notifyListeners();
  }

  @override
  void dispose() {
    _suscripcion?.cancel();
    super.dispose();
  }
}
