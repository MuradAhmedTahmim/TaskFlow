import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'router.dart';
import 'services/api.dart';
import 'services/api_client.dart';
import 'services/auth_provider.dart';
import 'services/notification_center.dart';
import 'services/theme_controller.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final client = ApiClient();
  final auth = AuthProvider(client);
  final theme = ThemeController();
  await Future.wait([auth.init(), theme.load()]);
  final api = TaskFlowApi(client);
  runApp(TaskFlowApp(auth: auth, api: api, notifications: NotificationCenter(api, auth), theme: theme));
}

class TaskFlowApp extends StatefulWidget {
  const TaskFlowApp({
    super.key,
    required this.auth,
    required this.api,
    required this.notifications,
    required this.theme,
  });
  final AuthProvider auth;
  final TaskFlowApi api;
  final NotificationCenter notifications;
  final ThemeController theme;

  @override
  State<TaskFlowApp> createState() => _TaskFlowAppState();
}

class _TaskFlowAppState extends State<TaskFlowApp> {
  late final router = buildRouter(widget.auth);
  final _light = buildTheme(Brightness.light);
  final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: widget.auth),
        Provider.value(value: widget.api),
        ChangeNotifierProvider.value(value: widget.notifications),
        ChangeNotifierProvider.value(value: widget.theme),
      ],
      child: ListenableBuilder(
        listenable: widget.theme,
        builder: (context, _) => MaterialApp.router(
          title: AppConfig.appName,
          debugShowCheckedModeBanner: false,
          theme: _light,
          darkTheme: _dark,
          themeMode: widget.theme.mode,
          routerConfig: router,
        ),
      ),
    );
  }
}
