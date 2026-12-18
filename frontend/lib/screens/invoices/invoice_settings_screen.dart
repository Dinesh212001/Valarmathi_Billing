import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';

/// Invoice PDF header settings.
///
/// These preference keys intentionally match QuotationSettingsScreen so the
/// same Murugan image and company logo can be used by both document screens.
class InvoiceSettingsScreen extends StatefulWidget {
  const InvoiceSettingsScreen({super.key});

  static const String muruganImageKey = 'quotation_murugan_image_base64';
  static const String companyLogoKey = 'quotation_company_logo_base64';

  @override
  State<InvoiceSettingsScreen> createState() => _InvoiceSettingsScreenState();
}

class _InvoiceSettingsScreenState extends State<InvoiceSettingsScreen> {
  Uint8List? _muruganImage;
  Uint8List? _companyLogo;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final murugan = prefs.getString(InvoiceSettingsScreen.muruganImageKey);
      final logo = prefs.getString(InvoiceSettingsScreen.companyLogoKey);

      if (!mounted) return;
      setState(() {
        _muruganImage = _decodeImage(murugan);
        _companyLogo = _decodeImage(logo);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage('Could not load invoice images: $error', isError: true);
    }
  }

  Uint8List? _decodeImage(String? value) {
    if (value == null || value.isEmpty) return null;
    try {
      return base64Decode(value);
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickImage({
  required bool isMurugan,
}) async {
  try {
    final result = await FilePicker.pickFile(
      type: FileType.image,
    );

    if (result == null) return;

    final Uint8List bytes = await result.readAsBytes();

    if (bytes.isEmpty) {
      _showMessage(
        'Please select a valid image.',
        isError: true,
      );
      return;
    }

    if (!mounted) return;

    setState(() {
      if (isMurugan) {
        _muruganImage = bytes;
      } else {
        _companyLogo = bytes;
      }
    });
  } catch (error) {
    _showMessage(
      'Image selection failed: $error',
      isError: true,
    );
  }
}

  Future<void> _saveImages() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final muruganSaved = _muruganImage == null
          ? await prefs.remove(InvoiceSettingsScreen.muruganImageKey)
          : await prefs.setString(
              InvoiceSettingsScreen.muruganImageKey,
              base64Encode(_muruganImage!),
            );
      final logoSaved = _companyLogo == null
          ? await prefs.remove(InvoiceSettingsScreen.companyLogoKey)
          : await prefs.setString(
              InvoiceSettingsScreen.companyLogoKey,
              base64Encode(_companyLogo!),
            );

      if (!mounted) return;
      if (muruganSaved && logoSaved) {
        _showMessage('Invoice image settings saved successfully.');
      } else {
        _showMessage('Some image settings could not be saved.', isError: true);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Saving invoice images failed: $error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _removeImage({required bool isMurugan}) {
    setState(() {
      if (isMurugan) {
        _muruganImage = null;
      } else {
        _companyLogo = null;
      }
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : AppColors.brandGreen,
      ),
    );
  }

  Widget _imageCard({
    required String title,
    required String description,
    required IconData icon,
    required Uint8List? imageBytes,
    required VoidCallback onChoose,
    required VoidCallback onRemove,
  }) {
    return Card(
      elevation: 1,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.lightBlueBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.deepBlue),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.deepBlue,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              height: 180,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFF5F8FC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: imageBytes == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.image_outlined,
                          size: 42,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No image selected',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    )
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        imageBytes,
                        fit: BoxFit.contain,
                        width: double.infinity,
                        height: 170,
                        errorBuilder: (_, __, ___) => const Text(
                          'Unable to preview this image',
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: onChoose,
                  icon: const Icon(Icons.upload_file, size: 18),
                  label: Text(
                    imageBytes == null ? 'Choose Image' : 'Replace Image',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                  ),
                ),
                if (imageBytes != null)
                  OutlinedButton.icon(
                    onPressed: onRemove,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Remove'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.deepBlue,
        title: const Text(
          'Invoice Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 850;
                final cards = [
                  _imageCard(
                    title: 'Murugan Image',
                    description:
                        'Displayed on the left side of the invoice header.',
                    icon: Icons.temple_hindu_outlined,
                    imageBytes: _muruganImage,
                    onChoose: () => _pickImage(isMurugan: true),
                    onRemove: () => _removeImage(isMurugan: true),
                  ),
                  _imageCard(
                    title: 'Valarmathi Industries Logo',
                    description:
                        'Displayed on the right side of the invoice header.',
                    icon: Icons.business_outlined,
                    imageBytes: _companyLogo,
                    onChoose: () => _pickImage(isMurugan: false),
                    onRemove: () => _removeImage(isMurugan: false),
                  ),
                ];

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: ListView(
                      padding: const EdgeInsets.all(18),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.lightBlueBackground,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: AppColors.deepBlue,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Choose the two header images independently. '
                                  'Save your changes before exporting an invoice. '
                                  'These settings use the same saved header images '
                                  'as Quotation Settings.',
                                  style: TextStyle(height: 1.4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (isWide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: cards[0]),
                              const SizedBox(width: 16),
                              Expanded(child: cards[1]),
                            ],
                          )
                        else ...[
                          cards[0],
                          const SizedBox(height: 14),
                          cards[1],
                        ],
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _isSaving ? null : _saveImages,
                            icon: _isSaving
                                ? const SizedBox(
                                    width: 17,
                                    height: 17,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.save_outlined),
                            label: Text(
                              _isSaving ? 'Saving...' : 'Save Settings',
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 15,
                              ),
                              backgroundColor: AppColors.primaryBlue,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
