import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ist_date.dart';
import '../../../data/models/banner_model.dart';
import '../../../data/models/product_model.dart';
import '../../core/fcc_theme.dart';
import 'catalog_view_model.dart';

class CatalogView extends StatefulWidget {
  const CatalogView({
    super.key,
    required this.viewModel,
    required this.onShowMessage,
  });

  final CatalogViewModel viewModel;
  final void Function(String message, {bool isError}) onShowMessage;

  @override
  State<CatalogView> createState() => _CatalogViewState();
}

class _CatalogViewState extends State<CatalogView> {
  final _pNameCtrl = TextEditingController();
  final _pPriceCtrl = TextEditingController();
  String _pUnit = 'kg';

  final _bTitleCtrl = TextEditingController();
  final _bLabelCtrl = TextEditingController(text: 'FRESH TODAY');
  final _bOrderCtrl = TextEditingController(text: '0');

  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _pNameCtrl.dispose();
    _pPriceCtrl.dispose();
    _bTitleCtrl.dispose();
    _bLabelCtrl.dispose();
    _bOrderCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        return RefreshIndicator(
          color: FccTheme.primaryGreen,
          onRefresh: vm.loadAll,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            children: [
              SegmentedButton<CatalogSubTab>(
                segments: [
                  ButtonSegment(
                    value: CatalogSubTab.products,
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: Text('Products (${vm.products.length})'),
                  ),
                  ButtonSegment(
                    value: CatalogSubTab.banners,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text('Banners (${vm.banners.length})'),
                  ),
                ],
                selected: {vm.subTab},
                onSelectionChanged: (sel) => vm.setSubTab(sel.first),
              ),
              const SizedBox(height: 12),
              if (vm.subTab == CatalogSubTab.products)
                ..._buildProductsSection(vm)
              else
                ..._buildBannersSection(vm),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _buildProductsSection(CatalogViewModel vm) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add New Chicken Cut',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pNameCtrl,
                decoration: const InputDecoration(labelText: 'Product Name'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _pUnit,
                      decoration: const InputDecoration(labelText: 'Unit'),
                      items: const [
                        DropdownMenuItem(value: 'kg', child: Text('kg')),
                        DropdownMenuItem(value: 'piece', child: Text('piece')),
                        DropdownMenuItem(value: 'pack', child: Text('pack')),
                      ],
                      onChanged: (v) => setState(() => _pUnit = v ?? 'kg'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _pPriceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Price (₹)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                  onPressed: _submitAddProduct,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Product'),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (vm.products.isEmpty && vm.isLoading)
        const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
      else if (vm.products.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No products yet.')),
          ),
        )
      else
        ...vm.products.map(
          (p) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildProductCard(vm, p),
          ),
        ),
    ];
  }

  Widget _buildProductCard(CatalogViewModel vm, ProductModel p) {
    final uploading = vm.isUploading(p.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: p.imageUrl.isNotEmpty
                      ? Image.network(
                          p.imageUrl,
                          width: 56,
                          height: 56,
                          fit: BoxFit.cover,
                          semanticLabel: '${p.name} product photo',
                          errorBuilder: (_, __, ___) => _placeholderBox(Icons.restaurant),
                        )
                      : _placeholderBox(Icons.restaurant),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              p.name,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: p.active ? FccTheme.greenPale : FccTheme.dangerBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              p.active ? 'Active' : 'Hidden',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.active ? FccTheme.primaryGreen : FccTheme.dangerRed,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        '${IstDate.formatRupees(p.price)} / ${p.unit}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: FccTheme.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: uploading ? null : () => _pickAndUploadProductPhoto(p),
                  icon: uploading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.photo_camera_outlined, size: 17),
                  label: Text(p.imageUrl.isEmpty ? 'Add Photo' : 'Change Photo'),
                ),
                OutlinedButton(
                  onPressed: () => _toggleProduct(p),
                  child: Text(p.active ? 'Hide' : 'Show'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openEditProductDialog(p),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Edit'),
                ),
                IconButton(
                  tooltip: 'Delete ${p.name}',
                  onPressed: () => _deleteProduct(p),
                  color: FccTheme.dangerRed,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBannersSection(CatalogViewModel vm) {
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Promotional Banner',
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _bTitleCtrl,
                decoration: const InputDecoration(labelText: 'Banner Title'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _bLabelCtrl,
                      decoration: const InputDecoration(labelText: 'Badge Label'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _bOrderCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Order'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                  onPressed: _submitAddBanner,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Banner'),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      if (vm.banners.isEmpty && vm.isLoading)
        const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
      else if (vm.banners.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No banners yet.')),
          ),
        )
      else
        ...vm.banners.map(
          (b) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _buildBannerCard(vm, b),
          ),
        ),
    ];
  }

  Widget _buildBannerCard(CatalogViewModel vm, BannerModel b) {
    final uploading = vm.isUploading(b.id);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: b.imageUrl.isNotEmpty
                      ? Image.network(
                          b.imageUrl,
                          width: 84,
                          height: 48,
                          fit: BoxFit.cover,
                          semanticLabel: '${b.title} banner image',
                          errorBuilder: (_, __, ___) => _placeholderBox(Icons.image, w: 84, h: 48),
                        )
                      : _placeholderBox(Icons.image, w: 84, h: 48),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.title,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${b.label} · Order: ${b.sortOrder} · ${b.active ? "Active" : "Inactive"}',
                        style: const TextStyle(fontSize: 12, color: FccTheme.mutedGray),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: uploading ? null : () => _pickAndUploadBannerPhoto(b),
                  icon: uploading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload, size: 17),
                  label: Text(b.imageUrl.isEmpty ? 'Upload Image' : 'Change'),
                ),
                OutlinedButton(
                  onPressed: () => _toggleBanner(b),
                  child: Text(b.active ? 'Disable' : 'Enable'),
                ),
                IconButton(
                  tooltip: 'Delete ${b.title}',
                  onPressed: () => _deleteBanner(b),
                  color: FccTheme.dangerRed,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholderBox(IconData icon, {double w = 56, double h = 56}) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: FccTheme.greenPale,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: FccTheme.primaryGreen),
    );
  }

  Future<void> _submitAddProduct() async {
    final name = _pNameCtrl.text.trim();
    final price = double.tryParse(_pPriceCtrl.text.trim());
    if (name.isEmpty || price == null || price <= 0) {
      widget.onShowMessage('Enter valid product name and price > ₹0.', isError: true);
      return;
    }
    try {
      await widget.viewModel.addProduct(name: name, unit: _pUnit, price: price);
      _pNameCtrl.clear();
      _pPriceCtrl.clear();
      widget.onShowMessage('Product added!');
    } catch (e) {
      widget.onShowMessage('Error adding product: $e', isError: true);
    }
  }

  Future<void> _pickAndUploadProductPhoto(ProductModel p) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1200);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      widget.onShowMessage('Max image size is 5 MB.', isError: true);
      return;
    }
    final ext = picked.name.split('.').last;
    try {
      await widget.viewModel.uploadProductPhoto(p.id, bytes, ext, picked.mimeType ?? 'image/jpeg');
      widget.onShowMessage('Product photo uploaded!');
    } catch (e) {
      widget.onShowMessage('Upload failed: $e', isError: true);
    }
  }

  Future<void> _toggleProduct(ProductModel p) async {
    try {
      await widget.viewModel.toggleProduct(p);
      widget.onShowMessage('Product updated.');
    } catch (e) {
      widget.onShowMessage('Update failed: $e', isError: true);
    }
  }

  Future<void> _openEditProductDialog(ProductModel p) async {
    final nameCtrl = TextEditingController(text: p.name);
    final priceCtrl = TextEditingController(text: p.price.toStringAsFixed(0));
    var unit = ['kg', 'piece', 'pack'].contains(p.unit) ? p.unit : 'kg';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDState) => AlertDialog(
          scrollable: true,
          title: const Text('Edit Product'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: unit,
                decoration: const InputDecoration(labelText: 'Unit'),
                items: const [
                  DropdownMenuItem(value: 'kg', child: Text('kg')),
                  DropdownMenuItem(value: 'piece', child: Text('piece')),
                  DropdownMenuItem(value: 'pack', child: Text('pack')),
                ],
                onChanged: (v) => setDState(() => unit = v ?? 'kg'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: priceCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Price (₹)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(dCtx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final newName = nameCtrl.text.trim();
    final newPrice = double.tryParse(priceCtrl.text.trim());
    nameCtrl.dispose();
    priceCtrl.dispose();

    if (saved != true) return;
    if (newName.isEmpty || newPrice == null || newPrice <= 0) {
      widget.onShowMessage('Invalid product details.', isError: true);
      return;
    }
    try {
      await widget.viewModel.editProduct(p.id, name: newName, unit: unit, price: newPrice);
      widget.onShowMessage('Product updated!');
    } catch (e) {
      widget.onShowMessage('Update failed: $e', isError: true);
    }
  }

  Future<void> _deleteProduct(ProductModel p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Delete "${p.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: FccTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.viewModel.deleteProduct(p.id);
      widget.onShowMessage('Product deleted.');
    } catch (e) {
      widget.onShowMessage('Delete failed: $e', isError: true);
    }
  }

  Future<void> _submitAddBanner() async {
    final title = _bTitleCtrl.text.trim();
    final label = _bLabelCtrl.text.trim().isEmpty ? 'FRESH TODAY' : _bLabelCtrl.text.trim();
    final sortOrder = int.tryParse(_bOrderCtrl.text.trim()) ?? 0;
    if (title.isEmpty) {
      widget.onShowMessage('Enter banner title.', isError: true);
      return;
    }
    try {
      await widget.viewModel.addBanner(title: title, label: label, sortOrder: sortOrder);
      _bTitleCtrl.clear();
      _bLabelCtrl.text = 'FRESH TODAY';
      _bOrderCtrl.text = '0';
      widget.onShowMessage('Banner added!');
    } catch (e) {
      widget.onShowMessage('Error adding banner: $e', isError: true);
    }
  }

  Future<void> _pickAndUploadBannerPhoto(BannerModel b) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 5 * 1024 * 1024) {
      widget.onShowMessage('Max image size is 5 MB.', isError: true);
      return;
    }
    final ext = picked.name.split('.').last;
    try {
      await widget.viewModel.uploadBannerPhoto(b.id, bytes, ext, picked.mimeType ?? 'image/jpeg');
      widget.onShowMessage('Banner image uploaded!');
    } catch (e) {
      widget.onShowMessage('Upload failed: $e', isError: true);
    }
  }

  Future<void> _toggleBanner(BannerModel b) async {
    try {
      await widget.viewModel.toggleBanner(b);
      widget.onShowMessage('Banner updated.');
    } catch (e) {
      widget.onShowMessage('Update failed: $e', isError: true);
    }
  }

  Future<void> _deleteBanner(BannerModel b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Banner'),
        content: Text('Delete "${b.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: FccTheme.dangerRed),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.viewModel.deleteBanner(b.id);
      widget.onShowMessage('Banner deleted.');
    } catch (e) {
      widget.onShowMessage('Delete failed: $e', isError: true);
    }
  }
}
