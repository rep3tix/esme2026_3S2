import 'package:esme26/data/models/user.dart';
import 'package:flutter/material.dart';

class AdminDashboardWidget extends StatefulWidget {
  final List<User> users;
  final Future<void> Function(User user) onDeleteUser;
  final Future<void> Function() onDeleteAllUsers;

  const AdminDashboardWidget({
    super.key,
    required this.users,
    required this.onDeleteUser,
    required this.onDeleteAllUsers,
  });

  @override
  State<AdminDashboardWidget> createState() => _AdminDashboardWidgetState();
}

class _AdminDashboardWidgetState extends State<AdminDashboardWidget> {
  TextEditingController searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // ---------- Outils ----------

  DateTime _birthDate(User user) =>
      DateTime.fromMillisecondsSinceEpoch(user.birthDateInMillisFromEpoch);

  int _age(User user) {
    final birth = _birthDate(user);
    final now = DateTime.now();
    int age = now.year - birth.year;
    if (now.month < birth.month ||
        (now.month == birth.month && now.day < birth.day)) {
      age--;
    }
    return age;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  String _initials(User user) {
    final first = user.firstName.isNotEmpty ? user.firstName[0] : '';
    final last = user.lastName.isNotEmpty ? user.lastName[0] : '';
    return '$first$last'.toUpperCase();
  }

  List<User> get _filteredUsers {
    if (_query.isEmpty) return widget.users;
    final q = _query.toLowerCase();
    return widget.users.where((u) {
      return u.firstName.toLowerCase().contains(q) ||
          u.lastName.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q);
    }).toList();
  }

  // ---------- Actions ----------

  Future<bool> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteUser(User user) async {
    final confirmed = await _confirm(
      title: 'Supprimer ce compte ?',
      message:
          'Le compte de ${user.firstName} ${user.lastName} (${user.email}) '
          'sera définitivement supprimé.',
      confirmLabel: 'Supprimer',
    );
    if (!confirmed) return;
    await widget.onDeleteUser(user);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Compte de ${user.firstName} supprimé')),
    );
  }

  Future<void> _deleteAll() async {
    final count = widget.users.length;
    final confirmed = await _confirm(
      title: 'Supprimer tous les comptes ?',
      message: 'Les $count comptes utilisateurs seront définitivement '
          'supprimés. Le compte administrateur est conservé.',
      confirmLabel: 'Tout supprimer',
    );
    if (!confirmed) return;
    await widget.onDeleteAllUsers();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$count comptes supprimés')),
    );
  }

  void _showDetails(User user) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: CircleAvatar(
                  radius: 32,
                  child: Text(_initials(user),
                      style: theme.textTheme.titleLarge),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${user.firstName} ${user.lastName}',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.alternate_email),
                title: const Text('Email'),
                subtitle: Text(user.email),
              ),
              ListTile(
                leading: const Icon(Icons.cake_outlined),
                title: const Text('Date de naissance'),
                subtitle: Text(
                    '${_formatDate(_birthDate(user))} (${_age(user)} ans)'),
              ),
              if (user.adress != null)
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: const Text('Adresse'),
                  subtitle: Text('${user.adress!.street}, '
                      '${user.adress!.postalCode} ${user.adress!.city}, '
                      '${user.adress!.country}'),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  _deleteUser(user);
                },
                icon: const Icon(Icons.delete_outline),
                label: const Text('Supprimer ce compte'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------- UI ----------

  Widget _statCard(String label, String value, IconData icon) {
    final theme = Theme.of(context);
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text(value, style: theme.textTheme.headlineMedium),
              Text(label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final users = _filteredUsers;
    final averageAge = widget.users.isEmpty
        ? '—'
        : (widget.users.map(_age).reduce((a, b) => a + b) /
                widget.users.length)
            .round()
            .toString();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // ----- Statistiques -----
        Row(
          children: [
            _statCard('Comptes', '${widget.users.length}', Icons.group_outlined),
            const SizedBox(width: 8),
            _statCard('Âge moyen', averageAge, Icons.cake_outlined),
          ],
        ),
        const SizedBox(height: 24),

        // ----- Comptes -----
        Text('Comptes utilisateurs', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        TextField(
          controller: searchController,
          decoration: InputDecoration(
            hintText: 'Rechercher un nom ou un email',
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            filled: true,
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.clear),
                    onPressed: () => setState(() {
                      searchController.clear();
                      _query = '';
                    }),
                  ),
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 12),

        if (users.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Icon(Icons.person_off_outlined,
                    size: 48, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(height: 8),
                Text(
                  widget.users.isEmpty
                      ? 'Aucun compte utilisateur'
                      : 'Aucun résultat pour « $_query »',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final user in users) ...[
                  ListTile(
                    leading: CircleAvatar(child: Text(_initials(user))),
                    title: Text('${user.firstName} ${user.lastName}'),
                    subtitle: Text('${user.email} · ${_age(user)} ans'),
                    onTap: () => _showDetails(user),
                    trailing: IconButton(
                      tooltip: 'Supprimer',
                      icon: Icon(Icons.delete_outline,
                          color: theme.colorScheme.error),
                      onPressed: () => _deleteUser(user),
                    ),
                  ),
                  if (user != users.last) const Divider(height: 1),
                ],
              ],
            ),
          ),

        // ----- Zone de danger -----
        if (widget.users.isNotEmpty) ...[
          const SizedBox(height: 24),
          Card(
            color: theme.colorScheme.errorContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Zone de danger',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onErrorContainer,
                      )),
                  const SizedBox(height: 4),
                  Text(
                    'Supprime tous les comptes utilisateurs. '
                    'Cette action est irréversible.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error,
                      foregroundColor: theme.colorScheme.onError,
                    ),
                    onPressed: _deleteAll,
                    icon: const Icon(Icons.delete_forever),
                    label: const Text('Supprimer tous les comptes'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
