import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/contact.dart';
import '../../models/guardian.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';

class ContactsTab extends StatefulWidget {
  const ContactsTab({super.key});

  @override
  State<ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<ContactsTab> {
  final TextEditingController _guardianEmailController =
      TextEditingController();

  bool _loading = true;
  String? _error;
  int _segmentIndex = 0;

  List<Contact> _contacts = const [];
  List<Guardian> _guardians = const [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _guardianEmailController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final appState = context.read<AppState>();
      final values = await Future.wait([
        appState.api.fetchContacts(),
        appState.api.fetchGuardians(),
      ]);

      if (!mounted) return;
      setState(() {
        _contacts = values[0] as List<Contact>;
        _guardians = values[1] as List<Guardian>;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _addGuardian() async {
    final email = _guardianEmailController.text.trim();
    if (email.isEmpty) return;

    try {
      await context.read<AppState>().api.addGuardian(email);
      _guardianEmailController.clear();
      await _loadData();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _removeGuardian(int guardianId) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Remove guardian?'),
            content: const Text('This guardian will no longer receive alerts.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Remove'),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted) return;
    if (!confirmed) return;

    try {
      await context.read<AppState>().api.removeGuardian(guardianId);
      await _loadData();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _createContact() async {
    final form = await _showContactDialog();
    if (!mounted) return;
    if (form == null) return;

    try {
      await context.read<AppState>().api.createContact(
        name: form.name,
        email: form.email,
        phone: form.phone,
        isPrimary: form.isPrimary,
      );
      await _loadData();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _editContact(Contact contact) async {
    final form = await _showContactDialog(existing: contact);
    if (!mounted) return;
    if (form == null) return;

    try {
      await context.read<AppState>().api.updateContact(
        contactId: contact.id,
        name: form.name,
        email: form.email,
        phone: form.phone,
        isPrimary: form.isPrimary,
      );
      await _loadData();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _deleteContact(Contact contact) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Delete contact?'),
            content: Text('Remove ${contact.name} from emergency contacts?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;

    if (!mounted) return;
    if (!confirmed) return;

    try {
      await context.read<AppState>().api.deleteContact(contact.id);
      await _loadData();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<_ContactFormResult?> _showContactDialog({Contact? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final emailController = TextEditingController(text: existing?.email ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');

    var isPrimary = existing?.isPrimary ?? false;

    final result = await showDialog<_ContactFormResult>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing == null ? 'Add Contact' : 'Edit Contact'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Phone (optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      value: isPrimary,
                      title: const Text('Mark as primary contact'),
                      contentPadding: EdgeInsets.zero,
                      onChanged: (value) {
                        setDialogState(() {
                          isPrimary = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final email = emailController.text.trim();
                    if (name.isEmpty || email.isEmpty) {
                      return;
                    }
                    Navigator.of(context).pop(
                      _ContactFormResult(
                        name: name,
                        email: email,
                        phone: phoneController.text.trim().isEmpty
                            ? null
                            : phoneController.text.trim(),
                        isPrimary: isPrimary,
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contacts'),
        actions: [
          IconButton(onPressed: _loadData, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: _segmentIndex == 1
          ? FloatingActionButton.extended(
              onPressed: _createContact,
              icon: const Icon(Icons.add),
              label: const Text('Add Contact'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Guardians'),
                      selected: _segmentIndex == 0,
                      onSelected: (_) => setState(() => _segmentIndex = 0),
                    ),
                    ChoiceChip(
                      label: const Text('Emergency Contacts'),
                      selected: _segmentIndex == 1,
                      onSelected: (_) => setState(() => _segmentIndex = 1),
                    ),
                  ],
                ),
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.all(12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF2E6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_error!),
                  ),
                const SizedBox(height: 8),
                Expanded(
                  child: _segmentIndex == 0
                      ? _buildGuardiansView()
                      : _buildContactsView(),
                ),
              ],
            ),
    );
  }

  Widget _buildGuardiansView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add Guardian by Email'),
                const SizedBox(height: 8),
                TextField(
                  controller: _guardianEmailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'guardian@email.com',
                    prefixIcon: Icon(Icons.person_add_alt_1),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _addGuardian,
                    child: const Text('Add Guardian'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (_guardians.isEmpty)
          const Text('No guardians added yet.')
        else
          ..._guardians.map(
            (guardian) => Card(
              child: ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(guardian.name),
                subtitle: Text(
                  '${guardian.email}${guardian.phone == null ? '' : '\n${guardian.phone}'}',
                ),
                isThreeLine: guardian.phone != null,
                trailing: IconButton(
                  onPressed: () => _removeGuardian(guardian.guardianId),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildContactsView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      children: [
        if (_contacts.isEmpty)
          const Text('No emergency contacts added yet.')
        else
          ..._contacts.map(
            (contact) => Card(
              child: ListTile(
                leading: Icon(
                  contact.isPrimary
                      ? Icons.star_rounded
                      : Icons.contact_phone_outlined,
                  color: contact.isPrimary
                      ? const Color(0xFFF57C00)
                      : Colors.grey.shade700,
                ),
                title: Text(contact.name),
                subtitle: Text(
                  '${contact.email}${contact.phone == null ? '' : '\n${contact.phone}'}',
                ),
                isThreeLine: contact.phone != null,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      _editContact(contact);
                    } else if (value == 'delete') {
                      _deleteContact(contact);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ContactFormResult {
  const _ContactFormResult({
    required this.name,
    required this.email,
    required this.phone,
    required this.isPrimary,
  });

  final String name;
  final String email;
  final String? phone;
  final bool isPrimary;
}
