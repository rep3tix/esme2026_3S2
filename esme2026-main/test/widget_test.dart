import 'dart:convert';
import 'dart:math';

import 'package:esme26/data/models/camera_detection.dart';
import 'package:esme26/data/services/pi_camera_client.dart';
import 'package:esme26/ui/widgets/camera_widget.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:esme26/data/models/adress.dart';
import 'package:esme26/data/models/detection.dart';
import 'package:esme26/data/services/drone_simulator.dart';
import 'package:esme26/ui/widgets/operator_home_widget.dart';
import 'package:esme26/data/models/user.dart';
import 'package:esme26/data/repositories/user_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esme26/main.dart';

/// Mot de passe admin, jamais écrit dans le code. À fournir au lancement :
///   flutter test --dart-define=ADMIN_PASSWORD=...
/// Sans lui, les tests qui ont besoin du mot de passe admin sont ignorés.
const adminPassword = String.fromEnvironment('ADMIN_PASSWORD');
const skipAdmin = adminPassword == '';

User sampleUser({String email = 'ada@exemple.fr'}) => User(
      firstName: 'Ada',
      lastName: 'Lovelace',
      email: email,
      birthDateInMillisFromEpoch: DateTime(2001, 5, 12).millisecondsSinceEpoch,
      adress: Adress(
        street: '1 rue de la Paix',
        city: 'Paris',
        postalCode: '75002',
        country: 'France',
      ),
    );

void main() {
  setUp(() {
    // Base clé-valeur vide et en mémoire pour chaque test.
    SharedPreferences.setMockInitialValues({});
  });

  group('UserRepository', () {
    test('crée un compte puis se connecte avec le bon mot de passe', () async {
      final repo = await UserRepository.open();
      expect(await repo.register(sampleUser(), 'motdepasse1'), isTrue);
      await repo.logout();

      final logged = await repo.login('ADA@exemple.fr ', 'motdepasse1');
      expect(logged?.firstName, 'Ada');
      expect(logged?.adress?.city, 'Paris');
    });

    test('crée un compte sans adresse', () async {
      final repo = await UserRepository.open();
      final user = User(
        firstName: 'Alan',
        lastName: 'Turing',
        email: 'alan@exemple.fr',
        birthDateInMillisFromEpoch:
            DateTime(1990, 6, 23).millisecondsSinceEpoch,
      );
      expect(await repo.register(user, 'motdepasse1'), isTrue);
      await repo.logout();

      final logged = await repo.login('alan@exemple.fr', 'motdepasse1');
      expect(logged?.firstName, 'Alan');
      expect(logged?.adress, isNull);
    });

    test('refuse un mauvais mot de passe', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      expect(await repo.login('ada@exemple.fr', 'mauvais'), isNull);
    });

    test('refuse un email déjà utilisé', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      expect(await repo.register(sampleUser(), 'autre1234'), isFalse);
    });

    test('ne stocke pas le mot de passe en clair', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      final prefs = await SharedPreferences.getInstance();
      final values = prefs.getKeys().map((k) => prefs.get(k).toString());
      expect(values.any((v) => v.contains('motdepasse1')), isFalse);
    });

    test('garde la session et la ferme à la déconnexion', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');

      final reopened = await UserRepository.open();
      expect(reopened.currentUser()?.email, 'ada@exemple.fr');

      await reopened.logout();
      expect(reopened.currentUser(), isNull);
    });
  });

  group('Administration', () {
    test("l'admin se connecte avec son mot de passe", () async {
      final repo = await UserRepository.open();
      final admin = await repo.login('admin', adminPassword);
      expect(admin, isNotNull);
      expect(repo.isAdmin(admin!), isTrue);
      expect(await repo.login('admin', '${adminPassword}x'), isNull);
    });

    test("le compte admin n'apparaît pas et ne peut pas être supprimé",
        () async {
      final repo = await UserRepository.open();
      expect(repo.allUsers(), isEmpty);
      expect(await repo.deleteUser('admin'), isFalse);
      expect(await repo.login('admin', adminPassword), isNotNull);
    });

    test('supprime un compte et sa session', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      await repo.register(sampleUser(email: 'bob@exemple.fr'), 'motdepasse1');

      expect(await repo.deleteUser('bob@exemple.fr'), isTrue);
      expect(repo.allUsers().map((u) => u.email), ['ada@exemple.fr']);
      expect(await repo.login('bob@exemple.fr', 'motdepasse1'), isNull);

      // Supprimer le compte connecté doit fermer sa session.
      await repo.login('ada@exemple.fr', 'motdepasse1');
      await repo.deleteUser('ada@exemple.fr');
      expect(repo.currentUser(), isNull);
    });

    test('supprime tous les comptes sauf admin', () async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      await repo.register(sampleUser(email: 'bob@exemple.fr'), 'motdepasse1');

      expect(await repo.deleteAllUsers(), 2);
      expect(repo.allUsers(), isEmpty);
      expect(await repo.login('admin', adminPassword), isNotNull);
    });

    testWidgets("l'admin voit les comptes et peut en supprimer un",
        (tester) async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      await repo.login('admin', adminPassword);

      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Administration'), findsOneWidget);
      expect(find.text('Ada Lovelace'), findsOneWidget);

      await tester.tap(find.byTooltip('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
      await tester.pumpAndSettle();

      expect(find.text('Ada Lovelace'), findsNothing);
      expect(find.text('Aucun compte utilisateur'), findsOneWidget);
      expect(repo.allUsers(), isEmpty);
    });
  }, skip: skipAdmin);

  group('Simulateur de drones', () {
    test('un drone apparaît au bord de la zone, à portée', () {
      final sim = DroneSimulator(random: Random(1));
      final d = sim.spawn()!;
      expect(d.inRange, isTrue);
      expect(d.distance, inInclusiveRange(3200, 4800));
      expect(d.status, DetectionStatus.nouvelle);
      expect(sim.pendingCount, 1);
      sim.dispose();
    });

    test('le niveau de menace suit la position et le classement', () {
      final sim = DroneSimulator(random: Random(1));
      expect(sim.threatLevel, ThreatLevel.normal);

      final d = sim.spawn()!;
      expect(sim.threatLevel, ThreatLevel.vigilance);

      d.x = 300;
      d.y = 300;
      expect(sim.threatLevel, ThreatLevel.alerte);

      sim.acknowledge(d, DetectionStatus.ami, 'Ada Lovelace');
      expect(sim.threatLevel, ThreatLevel.normal);
      expect(d.acknowledgedBy, 'Ada Lovelace');
      expect(sim.pendingCount, 0);
      sim.dispose();
    });

    test('un drone qui sort de la portée devient inactif', () {
      final sim = DroneSimulator(random: Random(1));
      final d = sim.spawn()!;
      d.x = DroneSimulator.maxRange + 100;
      d.y = 0;
      d.heading = 90; // vers l'est, il s'éloigne
      sim.tick();
      expect(d.inRange, isFalse);
      expect(sim.activeDetections.contains(d), isFalse);
      sim.dispose();
    });
  });

  group('Interface opérateur', () {
    Future<DroneSimulator> pumpOperator(WidgetTester tester) async {
      // Écran de la taille d'un téléphone (portrait).
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');
      // Pas de tick automatique pendant le test : on pilote à la main.
      final sim = DroneSimulator(
          random: Random(1), tickInterval: const Duration(days: 1));
      await tester.pumpWidget(MaterialApp(
        home: OperatorHomeWidget(
          user: sampleUser(),
          onLogout: () {},
          simulator: sim,
        ),
      ));
      return sim;
    }

    testWidgets('un nouveau drone déclenche une notification', (tester) async {
      final sim = await pumpOperator(tester);
      sim.spawn();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.textContaining('Nouveau drone détecté'), findsOneWidget);
      expect(find.text('VIGILANCE'), findsOneWidget);
      sim.dispose();
    });

    testWidgets("l'opérateur classe une détection en fausse alerte",
        (tester) async {
      final sim = await pumpOperator(tester);
      final d = sim.spawn()!;
      await tester.pump();

      await tester.tap(find.text('Détections').last);
      await tester.pump();
      await tester.tap(find.text('#${d.id} · ${d.droneType}'));
      await tester.pump(); // démarre l'animation d'ouverture
      await tester.pump(const Duration(milliseconds: 500));

      final button = find.text('Fausse alerte').last;
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 500));

      expect(d.status, DetectionStatus.fausseAlerte);
      expect(d.acknowledgedBy, 'Ada Lovelace');
      sim.dispose();
    });

    testWidgets('les onglets radar et capteurs s’affichent', (tester) async {
      final sim = await pumpOperator(tester);
      sim.spawn();
      await tester.pump();

      await tester.tap(find.text('Radar').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.textContaining('drone(s) dans la zone surveillée'),
          findsOneWidget);

      await tester.tap(find.text('Capteurs').last);
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Radar Nord'), findsOneWidget);
      sim.dispose();
    });
  });

  group('Caméra Raspberry Pi', () {
    const detectionsJson = {
      'timestamp': 1764240000.12,
      'frame': {'width': 1280, 'height': 720},
      'fps': 14.8,
      'model': 'drone.pt',
      'detections': [
        {
          'label': 'drone',
          'confidence': 0.91,
          'box': {'x': 0.42, 'y': 0.31, 'w': 0.08, 'h': 0.06},
        },
      ],
    };

    MockClient fakePi({bool fail = false}) => MockClient((request) async {
          if (fail) return http.Response('panne', 500);
          if (request.url.path == '/snapshot.jpg') {
            return http.Response.bytes([0xFF, 0xD8, 0xFF, 0xD9], 200);
          }
          return http.Response(jsonEncode(detectionsJson), 200);
        });

    test("transforme l'adresse saisie en URL", () {
      expect(PiCameraClient.parseAddress('192.168.1.42:8000').toString(),
          'http://192.168.1.42:8000');
      expect(PiCameraClient.parseAddress(' http://pi.local:8000/ ')?.host,
          'pi.local');
      expect(PiCameraClient.parseAddress(''), isNull);
      expect(PiCameraClient.parseAddress('ftp://192.168.1.42'), isNull);
    });

    test('lit le JSON des détections', () {
      final r = CameraDetectionsResponse.fromJson(detectionsJson);
      expect(r.detections.single.label, 'drone');
      expect(r.detections.single.box.left, closeTo(0.42, 1e-9));
      expect(r.detections.single.box.width, closeTo(0.08, 1e-9));
      expect(r.frameSize?.width, 1280);
      expect(r.fps, 14.8);
    });

    test("récupère l'image et les détections", () async {
      final client = PiCameraClient(
          baseUrl: Uri.parse('http://192.168.1.42:8000'), client: fakePi());
      await client.poll();
      expect(client.state, CameraConnection.connected);
      expect(client.image, isNotNull);
      expect(client.detections, hasLength(1));
      expect(client.model, 'drone.pt');
      client.dispose();
    });

    test('signale une Pi en panne', () async {
      final client = PiCameraClient(
          baseUrl: Uri.parse('http://192.168.1.42:8000'),
          client: fakePi(fail: true));
      await client.poll();
      expect(client.state, CameraConnection.error);
      expect(client.errorMessage, contains('500'));
      client.dispose();
    });

    testWidgets("sans adresse, l'écran demande de configurer la caméra",
        (tester) async {
      String? saved;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CameraWidget(address: null, onAddressChanged: (a) => saved = a),
        ),
      ));

      expect(find.text('Caméra non configurée'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '192.168.1.42:8000');
      await tester.tap(find.text('Se connecter à la caméra'));
      await tester.pump();
      expect(saved, 'http://192.168.1.42:8000');
    });

    testWidgets('affiche le direct et les drones détectés', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CameraWidget(
            address: 'http://192.168.1.42:8000',
            onAddressChanged: (_) {},
            clientBuilder: (uri) => PiCameraClient(
              baseUrl: uri,
              client: fakePi(),
              interval: const Duration(days: 1),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump();

      expect(find.text('EN DIRECT'), findsOneWidget);
      expect(find.text('1 objet(s) détecté(s) par la caméra'), findsOneWidget);
      expect(find.text('91 %'), findsOneWidget);
    });
  });

  group('Interface', () {
    testWidgets("l'accueil affiche les deux boutons", (tester) async {
      final repo = await UserRepository.open();
      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Se connecter'), findsOneWidget);
      expect(find.text('Créer un compte'), findsOneWidget);
    });

    testWidgets("un utilisateur déjà connecté arrive directement sur l'app",
        (tester) async {
      final repo = await UserRepository.open();
      await repo.register(sampleUser(), 'motdepasse1');

      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      expect(find.text('Bonjour Ada'), findsOneWidget);
      expect(find.text('Tableau de bord'), findsOneWidget);
    });

    testWidgets("l'inscription vide affiche les erreurs", (tester) async {
      final repo = await UserRepository.open();
      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Créer un compte'));
      await tester.pumpAndSettle();

      final submit = find.text("S'inscrire");
      await tester.scrollUntilVisible(submit, 300,
          scrollable: find
              .ancestor(of: find.text('Identité'), matching: find.byType(Scrollable))
              .first);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text('Merci de corriger les champs en rouge'), findsOneWidget);
      expect(find.text('Mot de passe obligatoire'), findsOneWidget);
      expect(repo.allUsers(), isEmpty);
    });

    testWidgets('la connexion échoue avec un compte inconnu', (tester) async {
      final repo = await UserRepository.open();
      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email ou identifiant'),
          'inconnu@exemple.fr');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'), 'motdepasse1');
      await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Email ou mot de passe incorrect'), findsOneWidget);
    });

    testWidgets("la connexion avec admin ouvre l'administration",
        (tester) async {
      final repo = await UserRepository.open();
      await tester.pumpWidget(MyApp(userRepository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.widgetWithText(TextFormField, 'Email ou identifiant'), 'admin');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'), adminPassword);
      await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Administration'), findsOneWidget);
    }, skip: skipAdmin);
  });
}
