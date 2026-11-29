import 'package:dart_identity_sdk/src/managers/application_preferences.dart';
import 'package:dart_identity_sdk/widgets/scaffold/appbar_search_field.dart';
import 'package:flutter/material.dart';

class PreferencesPage extends StatefulWidget {
  const PreferencesPage({super.key});

  @override
  State<PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<PreferencesPage> {
  bool _isSearching = false;
  String _searchQuery = '';
  late final List<MapEntry<String, String>> _preferences;

  @override
  void initState() {
    super.initState();
    final prefix = '${AppPreferences.private.domain}.';
    final keys = AppPreferences.global.getKeys().toList()..sort();
    _preferences = [
      for (final key in keys)
        if (key.startsWith(prefix))
          MapEntry(
            key.substring(prefix.length),
            AppPreferences.global.get(key)?.toString() ?? '',
          ),
    ]
        .where((entry) => !(entry.key.startsWith('table_sync_') &&
            entry.key.endsWith('_last_run')))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final query = _searchQuery.trim().toLowerCase();
    final preferences = _preferences
        .where((entry) =>
            entry.key.toLowerCase().contains(query) ||
            entry.value.toLowerCase().contains(query))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? AppBarSearchField(
                key: const ValueKey('preferences-search-field'),
                hintText: 'Buscar preferencias',
                onChanged: (value) => setState(() => _searchQuery = value),
              )
            : const Text('Preferencias'),
        actions: [
          IconButton(
            key: const ValueKey('preferences-search-button'),
            tooltip: _isSearching ? 'Cerrar búsqueda' : 'Buscar preferencias',
            onPressed: () => setState(() {
              _isSearching = !_isSearching;
              _searchQuery = '';
            }),
            icon: Icon(_isSearching ? Icons.close : Icons.search),
          ),
        ],
      ),
      body: SafeArea(
        child: preferences.isEmpty
            ? Center(
                child: Text(query.isEmpty
                    ? 'No hay preferencias'
                    : 'No se encontraron preferencias'),
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: preferences.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = preferences[index];
                  return ListTile(
                    title: Text(entry.key),
                    subtitle: SelectableText('Valor: ${entry.value}'),
                  );
                },
              ),
      ),
    );
  }
}
