import 'dart:convert';

import 'almacen_seguro.dart';
import 'propuestas.dart';

/// Persistencia cifrada de la cola de propuestas.
///
/// Guarda la cola como JSON dentro de [AlmacenSeguro] (Keychain/Keystore en
/// móvil, almacenamiento cifrado del navegador en web). Así la cola sobrevive
/// al cierre de la app. En móvil puede reemplazarse por SQLCipher sin cambiar
/// [PropuestaRepository].
class AlmacenPropuestasSeguro implements PropuestaAlmacen {
  AlmacenPropuestasSeguro(this._almacen);

  static const _clave = 'mediapp_propuestas_v1';

  final AlmacenSeguro _almacen;

  @override
  Future<List<PropuestaLocal>> cargar() async {
    final crudo = await _almacen.leer(_clave);
    if (crudo == null || crudo.isEmpty) return const [];
    final datos = jsonDecode(crudo);
    if (datos is! List) return const [];
    return datos
        .whereType<Map>()
        .map((e) => PropuestaLocal.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  @override
  Future<void> guardar(List<PropuestaLocal> items) async {
    final datos = jsonEncode(items.map((p) => p.toJson()).toList());
    await _almacen.escribir(_clave, datos);
  }
}
