import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/settings/settings_api_service.dart';
import '../../core/network/api_client.dart';
import '../../services/settings_service.dart';

class SettingsScreen extends StatefulWidget {
  final void Function(bool darkMode, int colorIndex)? onAppearanceChanged;

  const SettingsScreen({super.key, this.onAppearanceChanged});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color charcoal = Color(0xFF1C2226);
  static const Color green = Color(0xFFA3FF00);
  static const Color blue = Color(0xFF1476B5);
  static const Color cream = Color(0xFFF4F6F7);
  static const String _storageKey = 'valarmathi_settings_v1';

  int selectedSection = 0;
  bool isLoading = true;
  bool darkMode = false;
  bool gstEnabled = true;
  bool emailNotifications = true;
  bool lowStockNotifications = true;
  bool paymentReminderNotifications = true;
  bool invoiceLogoEnabled = true;
  bool gstInclusive = false;
  int nextInvoiceNumber = 1;
  int selectedThemeColor = 0;

  String? logoBase64;
  String logoFileName = '';

  final companyNameController = TextEditingController(
    text: 'Valarmathi Industries',
  );
  final taglineController = TextEditingController(
    text: 'Crafting Quality. Building Comfort.',
  );
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final addressController = TextEditingController();
  final gstinController = TextEditingController();
  final invoicePrefixController = TextEditingController(text: 'INV');
  final invoiceTermsController = TextEditingController(
    text: 'Payment due as per agreed terms.',
  );
  final startingNumberController = TextEditingController(text: '1');
  final numberPaddingController = TextEditingController(text: '3');
  final defaultGstController = TextEditingController(text: '18');
  final reorderLevelController = TextEditingController(text: '5');

  List<Map<String, dynamic>> _businessAccounts = const [];
  int? _selectedInvoiceAccountId;
  bool _isOwner = true;
  bool _loadingInvoiceNumber = false;
  bool _savingInvoiceNumber = false;
  String? _invoiceNumberError;
  String? _serverInvoicePreview;

  List<Map<String, dynamic>> businessAccounts = [];
  bool loadingBusinessAccounts = false;

  List<String> get sections => [
    'Company Profile',
    'Branches',
    'Users & Roles',
    'GST & Tax',
    'Invoice Settings',
    'Payment Methods',
    'Appearance',
    'Notifications',
    'Backup & Data',
  ];

  final List<Map<String, dynamic>> branches = [
    {
      'name': 'Salem Branch',
      'address': 'Salem, Tamil Nadu',
      'active': true,
      'default': true,
    },
    {
      'name': 'Chennai Branch',
      'address': 'Chennai, Tamil Nadu',
      'active': true,
      'default': false,
    },
    {
      'name': 'Coimbatore Branch',
      'address': 'Coimbatore, Tamil Nadu',
      'active': true,
      'default': false,
    },
  ];

  final List<Map<String, dynamic>> users = [
    {
      'name': 'Admin User',
      'email': 'admin@valarmathi.com',
      'role': 'Administrator',
      'active': true,
    },
    {
      'name': 'Sales Staff',
      'email': 'sales@valarmathi.com',
      'role': 'Sales',
      'active': true,
    },
    {
      'name': 'Inventory Staff',
      'email': 'inventory@valarmathi.com',
      'role': 'Inventory',
      'active': true,
    },
  ];

  final Map<String, bool> paymentMethods = {
    'Cash': true,
    'UPI': true,
    'Bank Transfer': true,
    'Card': true,
    'Cheque': false,
  };

  final List<int> gstRates = [0, 5, 12, 18, 28];
  final List<Color> themeColors = [
    charcoal,
    blue,
    green,
    Color(0xFF455A64),
    Color(0xFF2E7D32),
  ];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _loadBusinessAccounts();
  }

  @override
  void dispose() {
    for (final c in [
      companyNameController,
      taglineController,
      phoneController,
      emailController,
      addressController,
      gstinController,
      invoicePrefixController,
      invoiceTermsController,
      startingNumberController,
      numberPaddingController,
      defaultGstController,
      reorderLevelController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        final d = jsonDecode(raw) as Map<String, dynamic>;
        companyNameController.text =
            d['companyName'] ?? companyNameController.text;
        taglineController.text = d['tagline'] ?? taglineController.text;
        phoneController.text = d['phone'] ?? '';
        emailController.text = d['email'] ?? '';
        addressController.text = d['address'] ?? '';
        gstinController.text = d['gstin'] ?? '';
        invoicePrefixController.text = d['invoicePrefix'] ?? 'VI';
        invoiceTermsController.text =
            d['invoiceTerms'] ?? invoiceTermsController.text;
        startingNumberController.text = '${d['startingNumber'] ?? 1}';
        defaultGstController.text = '${d['defaultGst'] ?? 18}';
        reorderLevelController.text = '${d['reorderLevel'] ?? 5}';
        darkMode = d['darkMode'] ?? false;
        gstEnabled = d['gstEnabled'] ?? true;
        emailNotifications = d['emailNotifications'] ?? true;
        lowStockNotifications = d['lowStockNotifications'] ?? true;
        paymentReminderNotifications =
            d['paymentReminderNotifications'] ?? true;
        invoiceLogoEnabled = d['invoiceLogoEnabled'] ?? true;
        gstInclusive = d['gstInclusive'] ?? false;
        nextInvoiceNumber = d['nextInvoiceNumber'] ?? 1;
        selectedThemeColor = ((d['selectedThemeColor'] ?? 0) as int).clamp(
          0,
          4,
        );
        logoBase64 = d['logoBase64'];
        logoFileName = d['logoFileName'] ?? '';
        if (d['branches'] is List) {
          branches
            ..clear()
            ..addAll(
              (d['branches'] as List).map((e) => Map<String, dynamic>.from(e)),
            );
          if (!branches.any(
            (b) => (b['name'] as String?)?.toLowerCase() == 'coimbatore branch',
          )) {
            branches.add({
              'name': 'Coimbatore Branch',
              'address': 'Coimbatore, Tamil Nadu',
              'active': true,
              'default': false,
            });
          }
        }
        if (d['users'] is List) {
          users
            ..clear()
            ..addAll(
              (d['users'] as List).map((e) => Map<String, dynamic>.from(e)),
            );
        }
        if (d['paymentMethods'] is Map) {
          paymentMethods
            ..clear()
            ..addAll(Map<String, bool>.from(d['paymentMethods']));
        }
      } catch (_) {
        // If stored settings are malformed, use defaults.
      }
    }
    if (mounted) {
      setState(() => isLoading = false);
      widget.onAppearanceChanged?.call(darkMode, selectedThemeColor);
    }
    await _initInvoiceNumberSettings();
  }

  Future<void> _loadBusinessAccounts() async {
    if (!mounted) return;

    setState(() => loadingBusinessAccounts = true);

    try {
      final accounts = await SettingsApiService.instance
          .fetchBusinessAccounts();

      if (!mounted) return;

      setState(() {
        businessAccounts = accounts;
      });
    } catch (e) {
      if (mounted) {
        _message('Failed to load business accounts: $e');
      }
    } finally {
      if (mounted) {
        setState(() => loadingBusinessAccounts = false);
      }
    }
  }

  Future<void> _addBusinessAccount() async {
    final nameController = TextEditingController();
    final codeController = TextEditingController();
    final gstinController = TextEditingController();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Business Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Account Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: codeController,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Account Code'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: gstinController,
              textCapitalization: TextCapitalization.characters,
              maxLength: 15,
              decoration: const InputDecoration(
                labelText: 'GSTIN',
                hintText: '15-character GSTIN',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add Account'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final name = nameController.text.trim();
      final code = codeController.text.trim().toUpperCase();
      final gstin = gstinController.text.trim().toUpperCase();

      if (name.isEmpty || code.isEmpty) {
        _message('Account Name and Code are required.');
      } else if (gstin.isNotEmpty && gstin.length != 15) {
        _message('GSTIN must contain exactly 15 characters.');
      } else {
        try {
          await SettingsApiService.instance.createBusinessAccount(
            displayName: name,
            code: code,
            gstin: gstin,
          );

          await _loadBusinessAccounts();

          if (mounted) {
            _message('Business account added successfully.');
          }
        } catch (e) {
          if (mounted) {
            _message('Failed to add account: $e');
          }
        }
      }
    }

    nameController.dispose();
    codeController.dispose();
    gstinController.dispose();
  }

  Future<void> _editBusinessAccount(Map<String, dynamic> account) async {
    final id = int.tryParse(account['id'].toString());
    if (id == null) return;

    final nameController = TextEditingController(
      text: account['displayName']?.toString() ?? '',
    );

    final gstinController = TextEditingController(
      text: account['gstin']?.toString() ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Business Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Account Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: gstinController,
              textCapitalization: TextCapitalization.characters,
              maxLength: 15,
              decoration: const InputDecoration(
                labelText: 'GSTIN',
                hintText: '15-character GSTIN',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final name = nameController.text.trim();
      final gstin = gstinController.text.trim().toUpperCase();

      if (name.isEmpty) {
        _message('Account name is required.');
      } else if (gstin.isNotEmpty && gstin.length != 15) {
        _message('GSTIN must contain exactly 15 characters.');
      } else {
        try {
          await SettingsApiService.instance.updateBusinessAccount(
            id: id,
            displayName: name,
            gstin: gstin,
          );

          await _loadBusinessAccounts();

          if (mounted) {
            _message('Business account updated successfully.');
          }
        } catch (e) {
          if (mounted) {
            _message('Update failed: $e');
          }
        }
      }
    }

    nameController.dispose();
    gstinController.dispose();
  }

  Future<void> _initInvoiceNumberSettings() async {
    try {
      final results = await Future.wait([
        SettingsService.getBusinessAccounts(),
        SettingsService.isCurrentUserOwner(),
      ]);
      final accounts = results[0] as List<Map<String, dynamic>>;
      final isOwner = results[1] as bool;
      if (!mounted || accounts.isEmpty) return;

      final scopedId = int.tryParse(ApiClient.instance.accountScope ?? '');
      final hasScoped =
          scopedId != null &&
          accounts.any((a) => (a['id'] as num?)?.toInt() == scopedId);
      final initialId = hasScoped
          ? scopedId
          : (accounts.first['id'] as num).toInt();

      setState(() {
        _businessAccounts = accounts;
        _isOwner = isOwner;
        _selectedInvoiceAccountId ??= initialId;
      });
      await _loadInvoiceNumberSettings(_selectedInvoiceAccountId!);
    } catch (_) {
      // Offline / unauthenticated widget test fallback.
    }
  }

  Future<void> _loadInvoiceNumberSettings(int accountId) async {
    setState(() {
      _loadingInvoiceNumber = true;
      _invoiceNumberError = null;
    });
    try {
      final data = await SettingsService.getInvoiceNumberSettings(
        businessAccountId: accountId,
      );
      if (data != null && mounted) {
        setState(() {
          invoicePrefixController.text = '${data['prefix'] ?? 'INV'}';
          startingNumberController.text =
              '${data['effectiveNextNumber'] ?? data['nextNumber'] ?? 1}';
          numberPaddingController.text = '${data['numberPadding'] ?? 3}';
          _serverInvoicePreview = data['preview'] as String?;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _invoiceNumberError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingInvoiceNumber = false);
    }
  }

  String _computedInvoicePreview() {
    final prefix = invoicePrefixController.text.trim();
    final nextNum = int.tryParse(startingNumberController.text.trim()) ?? 1;
    final padding = (int.tryParse(numberPaddingController.text.trim()) ?? 3)
        .clamp(0, 10);
    return '$prefix${nextNum.toString().padLeft(padding, '0')}';
  }

  Future<void> _saveInvoiceNumberSettings() async {
    final accountId = _selectedInvoiceAccountId;
    if (accountId == null) {
      setState(() => _invoiceNumberError = 'Please select a business account.');
      _message('Please select a business account.');
      return;
    }
    final prefix = invoicePrefixController.text.trim();
    if (prefix.isEmpty || prefix.length > 20) {
      setState(
        () => _invoiceNumberError = 'Prefix must be 1 to 20 characters.',
      );
      return;
    }
    final nextNum = int.tryParse(startingNumberController.text.trim());
    if (nextNum == null || nextNum < 1) {
      setState(
        () =>
            _invoiceNumberError = 'Starting / next number must be at least 1.',
      );
      return;
    }
    final padding = int.tryParse(numberPaddingController.text.trim());
    if (padding == null || padding < 0 || padding > 10) {
      setState(
        () => _invoiceNumberError = 'Number padding must be between 0 and 10.',
      );
      return;
    }

    setState(() {
      _savingInvoiceNumber = true;
      _invoiceNumberError = null;
    });
    try {
      final saved = await SettingsService.saveInvoiceNumberSettings(
        businessAccountId: accountId,
        prefix: prefix,
        nextNumber: nextNum,
        numberPadding: padding,
      );
      if (!mounted) return;
      setState(() {
        invoicePrefixController.text = '${saved['prefix'] ?? prefix}';
        startingNumberController.text =
            '${saved['effectiveNextNumber'] ?? saved['nextNumber'] ?? nextNum}';
        numberPaddingController.text = '${saved['numberPadding'] ?? padding}';
        _serverInvoicePreview = saved['preview'] as String?;
      });
      await _loadInvoiceNumberSettings(accountId);
      await _saveSettings(showMessage: false);
      final adjusted = saved['adjustedFromHistorical'] == true;
      _message(
        adjusted
            ? 'Saved. Next number adjusted to ${saved['preview']} to avoid historical collision.'
            : 'Invoice number settings saved (${saved['preview']}).',
      );
    } catch (e) {
      if (mounted) setState(() => _invoiceNumberError = e.toString());
    } finally {
      if (mounted) setState(() => _savingInvoiceNumber = false);
    }
  }

  Map<String, dynamic> _settingsJson() => {
    'companyName': companyNameController.text,
    'tagline': taglineController.text,
    'phone': phoneController.text,
    'email': emailController.text,
    'address': addressController.text,
    'gstin': gstinController.text,
    'invoicePrefix': invoicePrefixController.text,
    'invoiceTerms': invoiceTermsController.text,
    'startingNumber': int.tryParse(startingNumberController.text) ?? 1,
    'defaultGst': double.tryParse(defaultGstController.text) ?? 18,
    'reorderLevel': int.tryParse(reorderLevelController.text) ?? 5,
    'darkMode': darkMode,
    'gstEnabled': gstEnabled,
    'emailNotifications': emailNotifications,
    'lowStockNotifications': lowStockNotifications,
    'paymentReminderNotifications': paymentReminderNotifications,
    'invoiceLogoEnabled': invoiceLogoEnabled,
    'gstInclusive': gstInclusive,
    'nextInvoiceNumber': nextInvoiceNumber,
    'selectedThemeColor': selectedThemeColor,
    'logoBase64': logoBase64,
    'logoFileName': logoFileName,
    'branches': branches,
    'users': users,
    'paymentMethods': paymentMethods,
  };

  Future<void> _saveSettings({bool showMessage = true}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_settingsJson()));
    if (!mounted) return;
    if (showMessage) _message('Settings saved successfully on this device.');
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickLogo() async {
    try {
      final pickedFiles = await FilePicker.pickFiles(type: FileType.image);
      if (pickedFiles.isEmpty) return;

      final file = pickedFiles.first;
      final bytes = await file.readAsBytes();
      if (!mounted) return;

      setState(() {
        logoBase64 = base64Encode(bytes);
        logoFileName = file.name;
      });
      await _saveSettings(showMessage: false);
      _message('Logo updated successfully.');
    } catch (e) {
      if (mounted) _message('Error selecting logo: $e');
    }
  }

  Future<void> _removeLogo() async {
    setState(() {
      logoBase64 = null;
      logoFileName = '';
    });
    await _saveSettings(showMessage: false);
    if (mounted) _message('Logo removed.');
  }

  Widget _logoWidget({double width = 140, double height = 110}) {
    if (logoBase64 != null) {
      try {
        return Image.memory(
          base64Decode(logoBase64!),
          width: width,
          height: height,
          fit: BoxFit.contain,
        );
      } catch (_) {}
    }
    return Image.asset(
      'assets/images/valarmathi_industries_logo.png',
      width: width,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Container(
        width: width,
        height: height,
        color: Colors.white,
        alignment: Alignment.center,
        child: const Icon(
          Icons.image_not_supported_outlined,
          size: 36,
          color: Colors.grey,
        ),
      ),
    );
  }

  IconData _sectionIcon(int index) {
    const icons = [
      Icons.business_outlined,
      Icons.store_outlined,
      Icons.people_outline,
      Icons.receipt_long_outlined,
      Icons.description_outlined,
      Icons.payments_outlined,
      Icons.palette_outlined,
      Icons.notifications_outlined,
      Icons.backup_outlined,
      Icons.shield_outlined,
    ];
    return icons[index];
  }

  Widget _sectionContent() {
    switch (selectedSection) {
      case 0:
        return _companyProfile();
      case 1:
        return _branches();
      case 2:
        return _users();
      case 3:
        return _gstSettings();
      case 4:
        return _invoiceSettings();
      case 5:
        return _paymentSettings();
      case 6:
        return _appearance();
      case 7:
        return _notifications();
      default:
        return _backup();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Center(child: CircularProgressIndicator());
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Text(
              'Manage company configuration and preferences',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 760) {
                    return Column(
                      children: [
                        SizedBox(
                          height: 58,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: sections.length,
                            itemBuilder: (_, i) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(sections[i]),
                                selected: selectedSection == i,
                                onSelected: (_) =>
                                    setState(() => selectedSection = i),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Expanded(child: _sectionContent()),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 230,
                        child: Card(
                          child: ListView(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            children: List.generate(
                              sections.length,
                              (i) => ListTile(
                                selected: selectedSection == i,
                                selectedTileColor: green.withOpacity(.12),
                                leading: Icon(
                                  _sectionIcon(i),
                                  color: selectedSection == i
                                      ? charcoal
                                      : Colors.grey,
                                ),
                                title: Text(
                                  sections[i],
                                  style: TextStyle(
                                    fontWeight: selectedSection == i
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                  ),
                                ),
                                onTap: () =>
                                    setState(() => selectedSection = i),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: _sectionContent()),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _panel(
    String title,
    String subtitle,
    List<Widget> children, {
    Widget? action,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (action != null) action,
              ],
            ),
            const SizedBox(height: 18),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _companyProfile() => SingleChildScrollView(
    child: _panel(
      'Company Profile',
      'Business details shown on documents and invoices',
      [
        _brandPreview(),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _pickLogo,
              icon: const Icon(Icons.upload),
              label: const Text('Upload / Change Logo'),
            ),
            if (logoBase64 != null)
              OutlinedButton.icon(
                onPressed: _removeLogo,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove Uploaded Logo'),
              ),
          ],
        ),
        if (logoFileName.isNotEmpty)
          Text(
            'Selected file: $logoFileName',
            style: const TextStyle(fontSize: 12),
          ),
        const SizedBox(height: 16),
        _field('Company Name', companyNameController),
        _field(
          'Tagline / Slogan',
          taglineController,
          onChanged: (_) => setState(() {}),
        ),
        _field('Phone Number', phoneController, keyboard: TextInputType.phone),
        _field(
          'Email Address',
          emailController,
          keyboard: TextInputType.emailAddress,
        ),
        _field('Company Address', addressController, maxLines: 3),
        _field(
          'GSTIN',
          gstinController,
          hint: '15-character GST identification number',
        ),
        _saveButton(),
      ],
    ),
  );

  Widget _brandPreview() => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: charcoal,
      borderRadius: BorderRadius.circular(16),
    ),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final logo = ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(4),
            child: _logoWidget(
              width: compact ? 130 : 150,
              height: compact ? 92 : 105,
            ),
          ),
        );
        final brandText = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              companyNameController.text.replaceAll(
                RegExp(r'\s+Industries?$', caseSensitive: false),
                '',
              ),
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 21 : 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'INDUSTRIES',
              style: TextStyle(
                color: green,
                fontWeight: FontWeight.bold,
                letterSpacing: 3,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              taglineController.text,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        );
        return compact
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [logo, const SizedBox(height: 12), brandText],
              )
            : Row(
                children: [
                  logo,
                  const SizedBox(width: 14),
                  Expanded(child: brandText),
                ],
              );
      },
    ),
  );
  Widget _branches() => SingleChildScrollView(
    child: _panel(
      'Business Account Management',
      'Manage business accounts and their individual GSTIN numbers',
      [
        Align(
          alignment: Alignment.centerRight,
          child: ElevatedButton.icon(
            onPressed: _addBusinessAccount,
            icon: const Icon(Icons.add),
            label: const Text('Add Account'),
          ),
        ),
        const SizedBox(height: 12),

        if (loadingBusinessAccounts)
          const Center(child: CircularProgressIndicator())
        else if (businessAccounts.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No business accounts found.'),
            ),
          )
        else
          ...businessAccounts.map((account) {
            final name =
                account['displayName']?.toString() ??
                account['code']?.toString() ??
                '';

            final code = account['code']?.toString() ?? '';

            final gstin = account['gstin']?.toString().trim().isNotEmpty == true
                ? account['gstin'].toString()
                : 'GSTIN not added';

            final isActive = account['isActive'] == true;

            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: green.withOpacity(0.18),
                  child: const Icon(Icons.business, color: charcoal),
                ),
                title: Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Code: $code\nGSTIN: $gstin\n'
                  '${isActive ? 'Active' : 'Inactive'}',
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      await _editBusinessAccount(account);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit Account / GSTIN'),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    ),
  );

  Future<void> _branchDialog({Map<String, dynamic>? branch}) async {
    final name = TextEditingController(text: branch?['name'] ?? '');
    final address = TextEditingController(text: branch?['address'] ?? '');
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(branch == null ? 'Add Branch' : 'Edit Branch'),
        content: Form(
          key: formKey,
          child: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Branch Name'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter branch name'
                      : null,
                ),
                TextFormField(
                  controller: address,
                  decoration: const InputDecoration(labelText: 'Address'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Enter address' : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              setState(() {
                if (branch == null)
                  branches.add({
                    'name': name.text.trim(),
                    'address': address.text.trim(),
                    'active': true,
                    'default': branches.isEmpty,
                  });
                else {
                  branch['name'] = name.text.trim();
                  branch['address'] = address.text.trim();
                }
              });
              Navigator.pop(ctx);
              _saveSettings(showMessage: false);
              _message('Branch saved.');
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    address.dispose();
  }

  Future<void> _deleteBranch(Map<String, dynamic> b) async {
    if (b['default'] == true) {
      _message('Set another branch as default before deleting this branch.');
      return;
    }
    final ok = await _confirm('Delete Branch', 'Delete ${b['name']}?');
    if (ok) {
      setState(() => branches.remove(b));
      await _saveSettings(showMessage: false);
      _message('Branch deleted.');
    }
  }

  Widget _users() => SingleChildScrollView(
    child: _panel(
      'Users & Roles',
      'Manage local user records and access roles',
      users
          .map(
            (u) => Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: cream,
                  child: Icon(Icons.person, color: charcoal),
                ),
                title: Text(u['name']),
                subtitle: Text(
                  '${u['email']} • ${u['active'] == true ? 'Active' : 'Inactive'}',
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _userDialog(user: u);
                    if (v == 'toggle') {
                      setState(() => u['active'] = !(u['active'] as bool));
                      _saveSettings(showMessage: false);
                    }
                    if (v == 'delete') _deleteUser(u);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text('Activate / Deactivate'),
                    ),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ),
            ),
          )
          .toList(),
      action: OutlinedButton.icon(
        onPressed: () => _userDialog(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add User'),
      ),
    ),
  );

  Future<void> _userDialog({Map<String, dynamic>? user}) async {
    final name = TextEditingController(text: user?['name'] ?? '');
    final email = TextEditingController(text: user?['email'] ?? '');
    String role = user?['role'] ?? 'Sales';
    final roles = [
      'Administrator',
      'Manager',
      'Sales',
      'Inventory',
      'Accounts',
    ];
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, dialogSet) => AlertDialog(
          title: Text(user == null ? 'Add User' : 'Edit User'),
          content: Form(
            key: formKey,
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'Full Name'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Enter name' : null,
                  ),
                  TextFormField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (v) => v == null || !v.contains('@')
                        ? 'Enter valid email'
                        : null,
                  ),
                  DropdownButtonFormField<String>(
                    value: role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: roles
                        .map(
                          (r) => DropdownMenuItem<String>(
                            value: r,
                            child: Text(r),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      dialogSet(() {
                        role = v ?? role;
                      });
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                setState(() {
                  if (user == null)
                    users.add({
                      'name': name.text.trim(),
                      'email': email.text.trim(),
                      'role': role,
                      'active': true,
                    });
                  else {
                    user['name'] = name.text.trim();
                    user['email'] = email.text.trim();
                    user['role'] = role;
                  }
                });
                Navigator.pop(ctx);
                _saveSettings(showMessage: false);
                _message('User saved.');
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    email.dispose();
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    if (u['role'] == 'Administrator') {
      _message('Administrator user cannot be deleted from this screen.');
      return;
    }
    final ok = await _confirm('Delete User', 'Delete ${u['name']}?');
    if (ok) {
      setState(() => users.remove(u));
      await _saveSettings(showMessage: false);
      _message('User deleted.');
    }
  }

  Widget _gstSettings() => SingleChildScrollView(
    child: _panel(
      'GST & Tax Settings',
      'Configure tax settings used for billing',
      [
        SwitchListTile(
          value: gstEnabled,
          onChanged: (v) => setState(() => gstEnabled = v),
          title: const Text('Enable GST'),
          contentPadding: EdgeInsets.zero,
        ),
        if (gstEnabled) ...[
          _field(
            'GSTIN',
            gstinController,
            hint: '15-character GST identification number',
          ),
          _field(
            'Default GST Rate (%)',
            defaultGstController,
            keyboard: const TextInputType.numberWithOptions(decimal: true),
          ),
          DropdownButtonFormField<double>(
            value: gstInclusive ? 1 : 0,
            decoration: const InputDecoration(labelText: 'Price Tax Mode'),
            items: const [
              DropdownMenuItem(value: 0, child: Text('GST exclusive')),
              DropdownMenuItem(value: 1, child: Text('GST inclusive')),
            ],
            onChanged: (v) => setState(() => gstInclusive = v == 1),
          ),
          const SizedBox(height: 10),
          const Text(
            'Available GST rates',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          Wrap(
            spacing: 8,
            children: gstRates
                .map((rate) => Chip(label: Text('$rate%')))
                .toList(),
          ),
          const SizedBox(height: 8),
          const Text(
            'Intra-state: CGST + SGST. Inter-state: IGST.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
        _saveButton(),
      ],
    ),
  );

  Widget _invoiceSettings() {
    final accounts = _businessAccounts;
    final isOwner = _isOwner;
    final livePreview = _computedInvoicePreview();

    return SingleChildScrollView(
      child: _panel(
        'Invoice Settings',
        'Customize account-scoped invoice numbering, branding, and terms',
        [
          if (accounts.isNotEmpty) ...[
            DropdownButtonFormField<int>(
              key: ValueKey(_selectedInvoiceAccountId),
              initialValue: _selectedInvoiceAccountId,
              decoration: const InputDecoration(
                labelText: 'Business Account',
                border: OutlineInputBorder(),
              ),
              items: accounts
                  .map(
                    (a) => DropdownMenuItem<int>(
                      value: (a['id'] as num).toInt(),
                      child: Text(
                        '${a['displayName'] ?? a['code'] ?? a['id']}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: _savingInvoiceNumber
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() => _selectedInvoiceAccountId = v);
                      _loadInvoiceNumberSettings(v);
                    },
            ),
            const SizedBox(height: 12),
          ],
          if (_loadingInvoiceNumber)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: LinearProgressIndicator(),
            ),
          if (_invoiceNumberError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _invoiceNumberError!,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          TextField(
            controller: invoicePrefixController,
            enabled: isOwner && !_savingInvoiceNumber,
            onChanged: (_) => setState(() => _serverInvoicePreview = null),
            decoration: const InputDecoration(
              labelText: 'Invoice Prefix',
              hintText: 'FZ',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: startingNumberController,
                  enabled: isOwner && !_savingInvoiceNumber,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) =>
                      setState(() => _serverInvoicePreview = null),
                  decoration: const InputDecoration(
                    labelText: 'Starting / Next Number',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: numberPaddingController,
                  enabled: isOwner && !_savingInvoiceNumber,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) =>
                      setState(() => _serverInvoicePreview = null),
                  decoration: const InputDecoration(
                    labelText: 'Number Padding (0-10)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cream,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Next Invoice Number Preview: ${_serverInvoicePreview ?? livePreview}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          if (!isOwner)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Only the Owner can modify invoice numbering settings.',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ),
          if (isOwner && accounts.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: _savingInvoiceNumber
                    ? null
                    : _saveInvoiceNumberSettings,
                icon: const Icon(Icons.save_outlined),
                label: Text(
                  _savingInvoiceNumber ? 'Saving...' : 'Save Invoice Numbering',
                ),
              ),
            ),
          const Divider(height: 28),
          SwitchListTile(
            value: invoiceLogoEnabled,
            onChanged: (v) => setState(() => invoiceLogoEnabled = v),
            title: const Text('Show company logo on invoices'),
            contentPadding: EdgeInsets.zero,
          ),
          _field('Terms & Conditions', invoiceTermsController, maxLines: 4),
          _saveButton(),
        ],
      ),
    );
  }

  Widget _paymentSettings() => SingleChildScrollView(
    child: _panel(
      'Payment Methods',
      'Choose the methods available when recording payments',
      paymentMethods.keys
          .map(
            (m) => SwitchListTile(
              value: paymentMethods[m]!,
              onChanged: (v) => setState(() => paymentMethods[m] = v),
              title: Text(m),
              secondary: Icon(Icons.payment, color: charcoal),
              contentPadding: EdgeInsets.zero,
            ),
          )
          .toList(),
      action: OutlinedButton.icon(
        onPressed: _addPaymentMethod,
        icon: const Icon(Icons.add),
        label: const Text('Add Method'),
      ),
    ),
  );

  Future<void> _addPaymentMethod() async {
    final c = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Payment Method'),
        content: TextField(
          controller: c,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Method name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final value = c.text.trim();
              if (value.isEmpty) return;
              if (paymentMethods.containsKey(value)) {
                _message('This method already exists.');
                return;
              }
              setState(() => paymentMethods[value] = true);
              Navigator.pop(ctx);
              _saveSettings(showMessage: false);
              _message('Payment method added.');
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    c.dispose();
  }

  Widget _appearance() => SingleChildScrollView(
    child: _panel('Appearance', 'Choose between light and dark mode', [
      SwitchListTile(
        value: darkMode,
        onChanged: (v) {
          setState(() => darkMode = v);
          // Keep the existing main.dart callback compatible; accent colors are removed.
          widget.onAppearanceChanged?.call(darkMode, 0);
          _saveSettings(showMessage: false);
        },
        title: const Text('Dark Mode'),
        subtitle: Text(
          darkMode ? 'Dark mode is enabled' : 'Light mode is enabled',
        ),
        secondary: Icon(darkMode ? Icons.dark_mode : Icons.light_mode),
        contentPadding: EdgeInsets.zero,
      ),
      const SizedBox(height: 12),
      _saveButton(),
    ]),
  );

  Widget _notifications() => SingleChildScrollView(
    child: _panel('Notifications', 'Configure reminders and alerts', [
      SwitchListTile(
        value: emailNotifications,
        onChanged: (v) => setState(() => emailNotifications = v),
        title: const Text('Email Notifications'),
        subtitle: const Text('Preference for email updates'),
        contentPadding: EdgeInsets.zero,
      ),
      SwitchListTile(
        value: lowStockNotifications,
        onChanged: (v) => setState(() => lowStockNotifications = v),
        title: const Text('Low Stock Alerts'),
        subtitle: const Text('Alert when stock reaches reorder level'),
        contentPadding: EdgeInsets.zero,
      ),
      _field(
        'Low Stock Reorder Level',
        reorderLevelController,
        keyboard: TextInputType.number,
      ),
      SwitchListTile(
        value: paymentReminderNotifications,
        onChanged: (v) => setState(() => paymentReminderNotifications = v),
        title: const Text('Payment Reminders'),
        subtitle: const Text('Preference for pending-payment reminders'),
        contentPadding: EdgeInsets.zero,
      ),
      _saveButton(),
    ]),
  );

  Widget _backup() => SingleChildScrollView(
    child: _panel(
      'Backup & Data',
      'Export, restore, or reset the settings stored on this device',
      [
        ListTile(
          leading: Icon(Icons.download_outlined, color: charcoal),
          title: const Text('Export Settings Backup'),
          subtitle: const Text('Copy a JSON backup of current settings'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _exportBackup,
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.restore, color: charcoal),
          title: const Text('Restore Settings Backup'),
          subtitle: const Text(
            'Paste a previously exported JSON settings backup',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: _restoreBackup,
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.restart_alt, color: Colors.red),
          title: const Text('Reset Settings'),
          subtitle: const Text('Restore settings to defaults on this device'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _resetSettings,
        ),
      ],
    ),
  );

  Future<void> _exportBackup() async {
    final json = const JsonEncoder.withIndent('  ').convert(_settingsJson());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Settings Backup JSON'),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(child: SelectableText(json)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: json));
              if (ctx.mounted) Navigator.pop(ctx);
              _message('Backup JSON copied to clipboard.');
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy Backup'),
          ),
        ],
      ),
    );
  }

  Future<void> _restoreBackup() async {
    final c = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Settings Backup'),
        content: SizedBox(
          width: 600,
          child: TextField(
            controller: c,
            maxLines: 10,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Paste backup JSON here',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                final data = jsonDecode(c.text) as Map<String, dynamic>;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString(_storageKey, jsonEncode(data));
                Navigator.pop(ctx);
                await _loadSettings();
                setState(() {});
                _message('Settings backup restored.');
              } catch (_) {
                _message(
                  'Invalid backup JSON. Please check the pasted content.',
                );
              }
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    c.dispose();
  }

  Future<void> _resetSettings() async {
    final ok = await _confirm(
      'Reset Settings',
      'This resets this Settings screen to default values. Continue?',
    );
    if (!ok) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    setState(() {
      companyNameController.text = 'Valarmathi Industries';
      taglineController.text = 'Crafting Quality. Building Comfort.';
      phoneController.clear();
      emailController.clear();
      addressController.clear();
      gstinController.clear();
      invoicePrefixController.text = 'VI';
      invoiceTermsController.text = 'Payment due as per agreed terms.';
      startingNumberController.text = '1';
      defaultGstController.text = '18';
      reorderLevelController.text = '5';
      darkMode = false;
      gstEnabled = true;
      emailNotifications = true;
      lowStockNotifications = true;
      paymentReminderNotifications = true;
      invoiceLogoEnabled = true;
      gstInclusive = false;
      logoBase64 = null;
      logoFileName = '';
      nextInvoiceNumber = 1;
      selectedThemeColor = 0;
      widget.onAppearanceChanged?.call(false, 0);
      branches
        ..clear()
        ..addAll([
          {
            'name': 'Salem Branch',
            'address': 'Salem, Tamil Nadu',
            'active': true,
            'default': true,
          },
          {
            'name': 'Chennai Branch',
            'address': 'Chennai, Tamil Nadu',
            'active': true,
            'default': false,
          },
          {
            'name': 'Coimbatore Branch',
            'address': 'Coimbatore, Tamil Nadu',
            'active': true,
            'default': false,
          },
        ]);
      users
        ..clear()
        ..addAll([
          {
            'name': 'Admin User',
            'email': 'admin@valarmathi.com',
            'role': 'Administrator',
            'active': true,
          },
          {
            'name': 'Sales Staff',
            'email': 'sales@valarmathi.com',
            'role': 'Sales',
            'active': true,
          },
          {
            'name': 'Inventory Staff',
            'email': 'inventory@valarmathi.com',
            'role': 'Inventory',
            'active': true,
          },
        ]);
      paymentMethods
        ..clear()
        ..addAll({
          'Cash': true,
          'UPI': true,
          'Bank Transfer': true,
          'Card': true,
          'Cheque': false,
        });
    });
    _message('Settings reset to defaults.');
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    int maxLines = 1,
    TextInputType? keyboard,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        maxLines: maxLines,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  Widget _saveButton() => Align(
    alignment: Alignment.centerRight,
    child: FilledButton.icon(
      style: FilledButton.styleFrom(backgroundColor: charcoal),
      onPressed: _saveSettings,
      icon: const Icon(Icons.save_outlined),
      label: const Text('Save Settings'),
    ),
  );

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm'),
              ),
            ],
          ),
        ) ??
        false;
  }
}
