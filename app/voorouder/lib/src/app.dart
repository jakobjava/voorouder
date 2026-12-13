/// The app: the start, or a tree open.
library;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'look/theme.dart';
import 'session.dart';
import 'shell/tree_shell.dart';
import 'welcome/welcome_page.dart';

class VoorouderApp extends StatelessWidget {
  const VoorouderApp({super.key, required this.app});

  final AppState app;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'voorouder',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    locale: const Locale('nl'),
    supportedLocales: const <Locale>[Locale('nl')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final session = app.session;
        if (session == null) return WelcomePage(app: app);
        return SessionScope(
          key: ObjectKey(session),
          session: session,
          child: TreeShell(app: app),
        );
      },
    ),
  );
}
