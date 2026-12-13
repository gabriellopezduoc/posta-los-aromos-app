import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacén de secretos de la app.
///
/// La implementación real usa Keychain (iOS/macOS), Keystore (Android) y el
/// almacenamiento cifrado del navegador (web). Los tests pueden inyectar una
/// implementación en memoria.
abstract class AlmacenSeguro {
  Future<String?> leer(String clave);
  Future<void> escribir(String clave, String valor);
  Future<void> eliminar(String clave);
}

/// Implementación con `flutter_secure_storage`.
///
/// En web solo funciona sobre HTTPS o `localhost`; la demo corre en
/// `127.0.0.1`, así que cumple esa condición.
class AlmacenSeguroNativo implements AlmacenSeguro {
  AlmacenSeguroNativo({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> leer(String clave) => _storage.read(key: clave);

  @override
  Future<void> escribir(String clave, String valor) =>
      _storage.write(key: clave, value: valor);

  @override
  Future<void> eliminar(String clave) => _storage.delete(key: clave);
}
