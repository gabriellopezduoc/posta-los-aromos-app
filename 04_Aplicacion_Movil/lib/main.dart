import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  // Necesario antes de usar almacenamiento seguro (Keychain/Keystore/web).
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MediappApp());
}
