import 'package:esme26/data/models/adress.dart';
import 'package:esme26/data/models/user.dart';
import 'package:esme26/data/repositories/user_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:esme26/main.dart';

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
          find.widgetWithText(TextFormField, 'Email'), 'inconnu@exemple.fr');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Mot de passe'), 'motdepasse1');
      await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Email ou mot de passe incorrect'), findsOneWidget);
    });
  });
}
