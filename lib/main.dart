import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/env.dart';
import 'presentation/widgets/youtube_player_host.dart';
import 'presentation/screens/library_screen.dart';
import 'application/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Carga e inicialización de variables de entorno (.env)
  await AppEnv.initialize();
  await _initializeSupabase();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(
    // ProviderScope es el contenedor raíz de Riverpod para inyección de dependencias
    const ProviderScope(child: MusicPlayerApp()),
  );
}

/// Conexión de la party. Si falla (sin config o sin red al abrir), la app
/// sigue funcionando: solo la party queda no disponible.
Future<void> _initializeSupabase() async {
  if (!AppEnv.hasSupabaseConfig) {
    debugPrint('[Party] Sin SUPABASE_URL / SUPABASE_PUBLISHABLE_KEY en .env');
    return;
  }
  try {
    await Supabase.initialize(
      url: AppEnv.supabaseUrl,
      publishableKey: AppEnv.supabasePublishableKey,
    );
  } catch (e) {
    debugPrint('[Party] No se pudo inicializar Supabase: $e');
  }
}

class MusicPlayerApp extends ConsumerStatefulWidget {
  const MusicPlayerApp({super.key});

  @override
  ConsumerState<MusicPlayerApp> createState() => _MusicPlayerAppState();
}

class _MusicPlayerAppState extends ConsumerState<MusicPlayerApp>
    with WidgetsBindingObserver {
  // Permite mostrar avisos sin importar qué pantalla esté abierta.
  final _scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      // Cuando la aplicación es destruida o removida de recientes
      ref.read(playerNotifierProvider.notifier).stop();
      ref.read(mediaNotificationServiceProvider).stopNotification();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeNotifierProvider);
    final tokens = themeState.tokens;
    // Mantiene viva la sincronización de la party mientras la app corre.
    ref.watch(partySyncControllerProvider);
    // Registra lo que se escucha para el inicio personalizado. listen y no
    // watch: lo mantiene vivo sin reconstruir toda la app en cada escucha.
    ref.listen(listeningHistoryProvider, (_, _) {});

    ref.listen(playerNotifierProvider.select((s) => s.playbackError), (
      previous,
      error,
    ) {
      if (error == null) return;
      _scaffoldMessengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    });

    // Ajuste dinámico de las barras del sistema (barra de estado y de navegación)
    final isDark = tokens.isDark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: tokens.background,
        systemNavigationBarIconBrightness: isDark
            ? Brightness.light
            : Brightness.dark,
      ),
    );

    return MaterialApp(
      title: AppEnv.appName,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      navigatorObservers: [YoutubePlayerHost.navigatorObserver],
      // El video de YouTube vive encima del Navigator para no reiniciarse
      // al navegar; Overlay.wrap le da el Overlay que necesita para dibujarse.
      builder: (context, child) => Overlay.wrap(
        child: Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const YoutubePlayerHost(),
          ],
        ),
      ),
      theme: tokens.toThemeData(),
      home: const LibraryScreen(),
    );
  }
}
