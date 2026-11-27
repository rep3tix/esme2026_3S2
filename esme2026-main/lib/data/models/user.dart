import 'package:esme26/data/models/adress.dart';

class User {
  final String firstName;
  final String lastName;
  final String email;
  final int birthDateInMillisFromEpoch;
  final Adress adress;

  User({required this.firstName,
   required this.lastName,
   required this.email,
   required this.birthDateInMillisFromEpoch,
   required this.adress});

  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        'birthDateInMillisFromEpoch': birthDateInMillisFromEpoch,
        'adress': adress.toJson(),
      };

  factory User.fromJson(Map<String, dynamic> json) => User(
        firstName: json['firstName'] as String,
        lastName: json['lastName'] as String,
        email: json['email'] as String,
        birthDateInMillisFromEpoch: json['birthDateInMillisFromEpoch'] as int,
        adress: Adress.fromJson(json['adress'] as Map<String, dynamic>),
      );
}
