import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import '../models/night_schedule.dart';
import '../services/night_mode_bridge.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_components.dart';

class ContactsScreen extends StatefulWidget {
  final List<WhitelistedContact> initialContacts;

  const ContactsScreen({super.key, required this.initialContacts});

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends State<ContactsScreen> {
  final TextEditingController _searchController = TextEditingController();
  late List<WhitelistedContact> _selected;
  List<Contact> _deviceContacts = [];
  bool _loading = true;
  bool _permissionDenied = false;
  String _query = '';
  String _activeGroupFilter = 'All';

  static const _groups = ['Family', 'Emergency', 'Other'];
  static const _filterChips = ['All', 'Selected', 'Family', 'Emergency'];

  @override
  void initState() {
    super.initState();
    _selected = List.of(widget.initialContacts);
    _loadContacts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _permissionDenied = false;
    });

    final granted = await FlutterContacts.requestPermission(readonly: true);
    if (!granted) {
      if (mounted) {
        setState(() {
          _loading = false;
          _permissionDenied = true;
        });
      }
      return;
    }

    final contacts = await FlutterContacts.getContacts(
      withProperties: true,
      withPhoto: false,
    );

    final withPhones = contacts.where((c) => c.phones.isNotEmpty).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));

    if (mounted) {
      setState(() {
        _deviceContacts = withPhones;
        _loading = false;
      });
    }
  }

  WhitelistedContact? _findSelected(String id) {
    for (final c in _selected) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _toggleContact(Contact contact) async {
    final phone = contact.phones.first.number;
    setState(() {
      if (_findSelected(contact.id) != null) {
        _selected.removeWhere((c) => c.id == contact.id);
      } else {
        final defaultGroup =
            _activeGroupFilter == 'Emergency' ? 'Emergency' : 'Family';
        _selected.add(
          WhitelistedContact(
            id: contact.id,
            name: contact.displayName,
            phone: phone,
            group: defaultGroup,
          ),
        );
      }
    });
    await NightModeBridge.saveAndSyncWhitelist(_selected);
  }

  Future<void> _cycleGroup(WhitelistedContact item) async {
    final idx = _groups.indexOf(item.group);
    final nextGroup = _groups[(idx + 1) % _groups.length];
    setState(() {
      _selected = _selected
          .map((c) => c.id == item.id ? c.copyWith(group: nextGroup) : c)
          .toList();
    });
    await NightModeBridge.saveAndSyncWhitelist(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _deviceContacts.where((c) {
      final sel = _findSelected(c.id);
      if (_activeGroupFilter == 'Selected' && sel == null) return false;
      if (_activeGroupFilter == 'Family' && sel?.group != 'Family') {
        return false;
      }
      if (_activeGroupFilter == 'Emergency' && sel?.group != 'Emergency') {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return c.displayName.toLowerCase().contains(q) ||
          c.phones.any((p) => p.number.contains(q));
    }).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_selected);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Allowed Contacts'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, size: 20),
            onPressed: () => Navigator.of(context).pop(_selected),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _selected.isNotEmpty
                        ? AppColors.accent
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _selected.isNotEmpty
                          ? AppColors.accent
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    '${_selected.length} selected',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _selected.isNotEmpty
                          ? AppColors.onAccent
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v.trim()),
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search contacts',
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  prefixIcon: const Icon(
                    Icons.search,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.accent),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filterChips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final chip = _filterChips[index];
                  final active = _activeGroupFilter == chip;
                  return TactilePress(
                    onTap: () => setState(() => _activeGroupFilter = chip),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? AppColors.accent : AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: active ? AppColors.accent : AppColors.border,
                        ),
                      ),
                      child: Text(
                        chip,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? AppColors.onAccent
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    )
                  : _permissionDenied
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Contacts permission is required to select allowed callers.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TactilePress(
                                  onTap: _loadContacts,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'Grant Permission',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.onAccent,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : filtered.isEmpty
                          ? const Center(
                              child: Text(
                                'No contacts found',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 14,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 24),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final contact = filtered[index];
                                final sel = _findSelected(contact.id);
                                final selected = sel != null;
                                final phone = contact.phones.first.number;
                                return Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: selected
                                          ? AppColors.accent
                                              .withValues(alpha: 0.5)
                                          : AppColors.border,
                                    ),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 4,
                                    ),
                                    title: Text(
                                      contact.displayName,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    subtitle: Text(
                                      phone,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (selected) ...[
                                          TactilePress(
                                            onTap: () => _cycleGroup(sel),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.accentBlueDim,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                sel.group,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                  color: AppColors.accentBlue,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                        ],
                                        Icon(
                                          selected
                                              ? Icons.check_circle
                                              : Icons.circle_outlined,
                                          size: 20,
                                          color: selected
                                              ? AppColors.accent
                                              : AppColors.textMuted,
                                        ),
                                      ],
                                    ),
                                    onTap: () => _toggleContact(contact),
                                  ),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
