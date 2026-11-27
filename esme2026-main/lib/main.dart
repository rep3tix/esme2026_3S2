import 'package:esme26/data/repositories/camera_settings_repository.dart';
import 'package:esme26/data/repositories/user_repository.dart';
import 'package:esme26/ui/widgets/admin_dashboard_widget.dart';
import 'package:esme26/ui/widgets/login_form_widget.dart';
import 'package:esme26/ui/widgets/onboarding_form_widget.dart';
import 'package:esme26/ui/widgets/operator_home_widget.dart';
import 'package:esme26/ui/widgets/welcome_widget.dart';
import 'package:esme26/data/models/user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Couleur principale de l'app : bleu radar.
const Color brandColor = Color(0xFF0091C7);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Ouverture de la base clé-valeur avant de lancer l'interface.
  final userRepository = await UserRepository.open();
  final cameraSettings = await CameraSettingsRepository.open();
  runApp(MyApp(
    userRepository: userRepository,
    cameraSettings: cameraSettings,
  ));
}

class MyApp extends StatelessWidget {
  final UserRepository userRepository;
  final CameraSettingsRepository? cameraSettings;
  const MyApp({
    super.key,
    required this.userRepository,
    this.cameraSettings,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,

      // Mode clair / sombre : suit automatiquement le réglage du système.
      theme: ThemeData(
        colorScheme: .fromSeed(
          seedColor: brandColor,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: .fromSeed(
          seedColor: brandColor,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,

      // Localisation : calendrier, boutons système, etc. en français.
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [
        Locale('fr', 'FR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: MyHomePage(
        userRepository: userRepository,
        cameraSettings: cameraSettings,
      ),
    );
  }
}

class MyHomePage extends StatefulWidget {
  final UserRepository userRepository;
  final CameraSettingsRepository? cameraSettings;
  const MyHomePage({
    super.key,
    required this.userRepository,
    this.cameraSettings,
  });

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  User? user;

  @override
  void initState() {
    super.initState();
    // Reste connecté si une session existe dans la base.
    user = widget.userRepository.currentUser();
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _openSignup() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (pageContext) => Scaffold(
        appBar: AppBar(title: const Text('Créer un compte')),
        body: OnboardingFormWidget(userCallback: (newUser, password) async {
          final created =
              await widget.userRepository.register(newUser, password);
          if (!pageContext.mounted) return;
          if (!created) {
            _showMessage(pageContext, 'Un compte existe déjà avec cet email');
            return;
          }
          Navigator.of(pageContext).pop();
          setState(() => user = newUser);
        }),
      ),
    ));
  }

  void _openLogin() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (pageContext) => Scaffold(
        appBar: AppBar(title: const Text('Connexion')),
        body: LoginFormWidget(loginCallback: (email, password) async {
          final loggedUser =
              await widget.userRepository.login(email, password);
          if (!pageContext.mounted) return;
          if (loggedUser == null) {
            _showMessage(pageContext, 'Email ou mot de passe incorrect');
            return;
          }
          Navigator.of(pageContext).pop();
          setState(() => user = loggedUser);
        }),
      ),
    ));
  }

  Future<void> _logout() async {
    await widget.userRepository.logout();
    setState(() => user = null);
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return Scaffold(
        body: WelcomeWidget(onLogin: _openLogin, onSignup: _openSignup),
      );
    }

    final repository = widget.userRepository;

    // ----- Interface administrateur -----
    if (repository.isAdmin(user!)) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Administration'),
          actions: [
            IconButton(
              tooltip: 'Se déconnecter',
              icon: const Icon(Icons.logout),
              onPressed: _logout,
            ),
          ],
        ),
        body: AdminDashboardWidget(
          users: repository.allUsers(),
          onDeleteUser: (deletedUser) async {
            await repository.deleteUser(deletedUser.email);
            setState(() {});
          },
          onDeleteAllUsers: () async {
            await repository.deleteAllUsers();
            setState(() {});
          },
        ),
      );
    }

    // ----- Interface opérateur -----
    return OperatorHomeWidget(
      user: user!,
      onLogout: _logout,
      cameraSettings: widget.cameraSettings,
    );
  }
}
