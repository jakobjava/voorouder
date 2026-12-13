import 'package:flutter/material.dart';

import 'src/app.dart';
import 'src/session.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppState();
  await app.reopen();
  runApp(VoorouderApp(app: app));
}
