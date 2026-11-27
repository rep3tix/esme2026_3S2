import 'package:esme26/data/models/adress.dart';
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

      expect(find.text('Bienvenue Ada Lovelace'), findsOneWidget);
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
