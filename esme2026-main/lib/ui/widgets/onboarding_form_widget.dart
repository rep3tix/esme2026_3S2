import 'package:esme26/data/models/adress.dart';
import 'package:esme26/data/models/user.dart';
import 'package:flutter/material.dart';

class OnboardingFormWidget extends StatefulWidget {
  final Function(User user, String password) userCallback;
  const OnboardingFormWidget({super.key, required this.userCallback});

  @override
  State<OnboardingFormWidget> createState() => _OnboardingFormWidgetState();
}

class _OnboardingFormWidgetState extends State<OnboardingFormWidget> {
  final _formKey = GlobalKey<FormState>();

  TextEditingController firstNameController = TextEditingController();
  TextEditingController lastNameController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController birthDateController = TextEditingController();
  TextEditingController streetController = TextEditingController();
  TextEditingController cityController = TextEditingController();
  TextEditingController postalCodeController = TextEditingController();
  TextEditingController countryController = TextEditingController();
  TextEditingController passwordController = TextEditingController();
  TextEditingController confirmPasswordController = TextEditingController();

  bool _obscurePassword = true;

  // Date choisie dans le sélecteur (le controller ne sert qu'à l'affichage).
  DateTime? _birthDate;

  @override
  void dispose() {
    firstNameController.dispose();
    lastNameController.dispose();
    emailController.dispose();
    birthDateController.dispose();
    streetController.dispose();
    cityController.dispose();
    postalCodeController.dispose();
    countryController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // ---------- Date de naissance ----------

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  int _ageFrom(DateTime birthDate) {
    final now = DateTime.now();
    int age = now.year - birthDate.year;
    final hadBirthdayThisYear = now.month > birthDate.month ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hadBirthdayThisYear) age--;
    return age;
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 20),
      firstDate: DateTime(1900),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Date de naissance',
      cancelText: 'Annuler',
      confirmText: 'Valider',
      fieldLabelText: 'Date de naissance',
      fieldHintText: 'jj/mm/aaaa',
      errorFormatText: 'Format invalide',
      errorInvalidText: 'Date hors limites',
    );
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        birthDateController.text = _formatDate(picked);
      });
    }
  }

  // ---------- Validation ----------

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return '$label obligatoire';
    return null;
  }

  String? _validateEmail(String? value) {
    final requiredError = _required(value, 'Email');
    if (requiredError != null) return requiredError;
    final emailRegex = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
    if (!emailRegex.hasMatch(value!.trim())) return 'Email invalide';
    return null;
  }

  String? _validateBirthDate(String? _) {
    if (_birthDate == null) return 'Date de naissance obligatoire';
    if (_ageFrom(_birthDate!) < 16) return 'Vous devez avoir au moins 16 ans';
    return null;
  }

  String? _validatePostalCode(String? value) {
    final requiredError = _required(value, 'Code postal');
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^[0-9A-Za-z -]{3,10}$').hasMatch(value!.trim())) {
      return 'Code postal invalide';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) return 'Mot de passe obligatoire';
    if (value.length < 8) return '8 caractères minimum';
    if (!RegExp(r'[0-9]').hasMatch(value)) return 'Au moins un chiffre';
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value != passwordController.text) {
      return 'Les mots de passe ne correspondent pas';
    }
    return null;
  }

  // ---------- Envoi ----------

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Merci de corriger les champs en rouge')),
      );
      return;
    }

    Adress adress = Adress(
      street: streetController.text.trim(),
      city: cityController.text.trim(),
      postalCode: postalCodeController.text.trim(),
      country: countryController.text.trim(),
    );

    widget.userCallback(User(
      firstName: firstNameController.text.trim(),
      lastName: lastNameController.text.trim(),
      email: emailController.text.trim(),
      adress: adress,
      birthDateInMillisFromEpoch: _birthDate!.millisecondsSinceEpoch,
    ), passwordController.text);
  }

  // ---------- UI ----------

  InputDecoration _decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      border: const OutlineInputBorder(),
      filled: true,
    );
  }

  Widget _section(String title, IconData icon, List<Widget> fields) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 16),
            for (final field in fields) ...[
              field,
              if (field != fields.last) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Renseignez vos informations pour accéder à l\'application.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),

          _section('Identité', Icons.person_outline, [
            TextFormField(
              controller: firstNameController,
              decoration: _decoration('Prénom', Icons.badge_outlined),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.givenName],
              validator: (v) => _required(v, 'Prénom'),
            ),
            TextFormField(
              controller: lastNameController,
              decoration: _decoration('Nom', Icons.badge_outlined),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.familyName],
              validator: (v) => _required(v, 'Nom'),
            ),
            TextFormField(
              controller: birthDateController,
              readOnly: true,
              onTap: _pickBirthDate,
              decoration: _decoration(
                'Date de naissance',
                Icons.cake_outlined,
                hint: 'Appuyez pour choisir',
              ).copyWith(
                suffixIcon: const Icon(Icons.calendar_month),
                helperText: _birthDate != null
                    ? '${_ageFrom(_birthDate!)} ans'
                    : null,
              ),
              validator: _validateBirthDate,
            ),
          ]),

          _section('Contact', Icons.mail_outline, [
            TextFormField(
              controller: emailController,
              decoration: _decoration('Email', Icons.alternate_email,
                  hint: 'nom@exemple.fr'),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              validator: _validateEmail,
            ),
          ]),

          _section('Sécurité', Icons.lock_outline, [
            TextFormField(
              controller: passwordController,
              obscureText: _obscurePassword,
              decoration: _decoration('Mot de passe', Icons.password).copyWith(
                helperText: '8 caractères minimum, dont un chiffre',
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Afficher' : 'Masquer',
                  icon: Icon(_obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: _validatePassword,
            ),
            TextFormField(
              controller: confirmPasswordController,
              obscureText: _obscurePassword,
              decoration: _decoration(
                  'Confirmer le mot de passe', Icons.password),
              textInputAction: TextInputAction.next,
              validator: _validateConfirmPassword,
            ),
          ]),

          _section('Adresse', Icons.home_outlined, [
            TextFormField(
              controller: streetController,
              decoration: _decoration('Rue', Icons.signpost_outlined),
              keyboardType: TextInputType.streetAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.streetAddressLine1],
              validator: (v) => _required(v, 'Rue'),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: postalCodeController,
                    decoration:
                        _decoration('Code postal', Icons.markunread_mailbox_outlined),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.postalCode],
                    validator: _validatePostalCode,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: cityController,
                    decoration: _decoration('Ville', Icons.location_city_outlined),
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.addressCity],
                    validator: (v) => _required(v, 'Ville'),
                  ),
                ),
              ],
            ),
            TextFormField(
              controller: countryController,
              decoration: _decoration('Pays', Icons.public),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.countryName],
              onFieldSubmitted: (_) => _submit(),
              validator: (v) => _required(v, 'Pays'),
            ),
          ]),

          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _submit,
            icon: const Icon(Icons.check),
            label: const Text('S\'inscrire'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
        ],
      ),
    );
  }
}
