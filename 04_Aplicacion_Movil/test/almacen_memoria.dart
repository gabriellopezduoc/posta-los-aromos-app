import 'package:mediapp_mobile/core/almacen_seguro.dart';

/// Almacén en memoria para pruebas. No se usa en la app real.
class AlmacenSeguroMemoria implements AlmacenSeguro {
  final Map<String, String> datos = {};

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> escribir(String clave, String valor) async {
    datos[clave] = valor;
  }

  @override
  Future<void> eliminar(String clave) async {
    datos.remove(clave);
  }
}
