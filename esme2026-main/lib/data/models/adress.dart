class Adress {
  final String street;
  final String city;
  final String postalCode;
  final String country;

  Adress({
    required this.street,
    required this.city,
    required this.postalCode,
    required this.country,
  });

  Map<String, dynamic> toJson() => {
        'street': street,
        'city': city,
        'postalCode': postalCode,
        'country': country,
      };

  factory Adress.fromJson(Map<String, dynamic> json) => Adress(
        street: json['street'] as String,
        city: json['city'] as String,
        postalCode: json['postalCode'] as String,
        country: json['country'] as String,
      );
}
