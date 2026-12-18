import 'package:flutter/material.dart';

import '../../../core/config.dart';
import '../../../data/models/area_model.dart';
import '../../core/fcc_theme.dart';
import 'areas_view_model.dart';

class AreasView extends StatefulWidget {
  const AreasView({
    super.key,
    required this.viewModel,
    required this.onShowMessage,
  });

  final AreasViewModel viewModel;
  final void Function(String message, {bool isError}) onShowMessage;

  @override
  State<AreasView> createState() => _AreasViewState();
}

class _AreasViewState extends State<AreasView> {
  final _otherChargeCtrl = TextEditingController(text: '50');
  bool _otherFree = false;
  String? _syncedOtherSignature;

  final _newNameCtrl = TextEditingController();
  final _newChargeCtrl = TextEditingController();
  bool _newFree = false;

  @override
  void dispose() {
    _otherChargeCtrl.dispose();
    _newNameCtrl.dispose();
    _newChargeCtrl.dispose();
    super.dispose();
  }

  void _syncOtherFieldsFromModel(AreaModel? other) {
    final sig = other == null
        ? 'null'
        : '${other.id}:${other.freeDelivery}:${other.deliveryCharge}';
    if (_syncedOtherSignature == sig) return;
    _syncedOtherSignature = sig;
    if (other == null) {
      _otherFree = false;
      _otherChargeCtrl.text = '50';
    } else {
      final charge = other.effectiveDeliveryCharge;
      _otherFree = charge <= 0;
      _otherChargeCtrl.text = _otherFree ? '0' : charge.toStringAsFixed(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        _syncOtherFieldsFromModel(vm.otherArea);

        return RefreshIndicator(
          color: FccTheme.primaryGreen,
          onRefresh: vm.loadAreas,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '${AppConfig.otherAreaName} Delivery Charge',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vm.otherArea == null
                            ? 'Default ₹50 active when customers select Other (Solapur City).'
                            : (vm.otherArea!.isEffectivelyFree
                                ? 'Current Other Area rate: Free Delivery'
                                : 'Current Other Area rate: ₹${vm.otherArea!.effectiveDeliveryCharge.toStringAsFixed(0)}'),
                        style: const TextStyle(fontSize: 12.5, color: FccTheme.mutedGray),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _otherChargeCtrl,
                              enabled: !_otherFree,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Charge (₹)'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilterChip(
                            label: const Text('Free Delivery'),
                            selected: _otherFree,
                            onSelected: (val) => setState(() {
                              _otherFree = val;
                              if (val) _otherChargeCtrl.text = '0';
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                          onPressed: _saveOtherArea,
                          child: const Text('Save Other Area Rate'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Add Solapur Locality',
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _newNameCtrl,
                        decoration: const InputDecoration(labelText: 'Locality / Area Name'),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _newChargeCtrl,
                              enabled: !_newFree,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Charge (₹)'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          FilterChip(
                            label: const Text('Free'),
                            selected: _newFree,
                            onSelected: (val) => setState(() {
                              _newFree = val;
                              if (val) _newChargeCtrl.text = '0';
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: FccTheme.primaryGreen),
                          onPressed: _addLocality,
                          icon: const Icon(Icons.add_location_alt_outlined),
                          label: const Text('Add Delivery Area'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (vm.regularAreas.isEmpty && vm.isLoading)
                const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
              else if (vm.regularAreas.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No areas added yet.')),
                  ),
                )
              else
                ...vm.regularAreas.map((a) {
                  final isFree = a.isEffectivelyFree;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: isFree ? FccTheme.greenPale : FccTheme.goldBg,
                                  child: Icon(
                                    isFree ? Icons.check : Icons.local_shipping_outlined,
                                    color: isFree ? FccTheme.primaryGreen : FccTheme.gold,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        a.name,
                                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        isFree
                                            ? 'Free Delivery'
                                            : '₹${a.effectiveDeliveryCharge.toStringAsFixed(0)} Delivery Charge',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: isFree ? FccTheme.primaryGreen : FccTheme.gold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                if (!isFree)
                                  TextButton(
                                    onPressed: () => _makeFree(a),
                                    child: Text('Set ${a.name} Free'),
                                  ),
                                IconButton(
                                  tooltip: 'Edit ${a.name}',
                                  onPressed: () => _openEditAreaDialog(a),
                                  icon: const Icon(Icons.edit_outlined),
                                  color: FccTheme.infoBlue,
                                ),
                                IconButton(
                                  tooltip: 'Delete ${a.name}',
                                  onPressed: () => _deleteArea(a),
                                  icon: const Icon(Icons.delete_outline),
                                  color: FccTheme.dangerRed,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveOtherArea() async {
    final parsed = _parseCharge(_otherFree, _otherChargeCtrl.text);
    if (parsed == null) {
      widget.onShowMessage('Enter valid non-negative charge or select Free.', isError: true);
      return;
    }
    try {
      await widget.viewModel.saveOtherAreaCharge(
        freeDelivery: parsed <= 0,
        deliveryCharge: parsed,
      );
      _syncedOtherSignature = null;
      widget.onShowMessage('Other Area rate saved!');
    } catch (e) {
      widget.onShowMessage('Error saving Other Area: $e', isError: true);
    }
  }

  Future<void> _addLocality() async {
    final name = _newNameCtrl.text.trim();
    if (name.isEmpty) {
      widget.onShowMessage('Enter locality name.', isError: true);
      return;
    }
    final parsed = _parseCharge(_newFree, _newChargeCtrl.text);
    if (parsed == null) {
      widget.onShowMessage('Enter valid delivery charge or check Free.', isError: true);
      return;
    }
    try {
      await widget.viewModel.addArea(
        name: name,
        freeDelivery: parsed <= 0,
        deliveryCharge: parsed,
      );
      _newNameCtrl.clear();
      _newChargeCtrl.clear();
      setState(() => _newFree = false);
      widget.onShowMessage('Area added!');
    } catch (e) {
      widget.onShowMessage('Error adding area: $e', isError: true);
    }
  }

  Future<void> _makeFree(AreaModel a) async {
    try {
      await widget.viewModel.makeAreaFree(a.id);
      widget.onShowMessage('${a.name} set to Free Delivery.');
    } catch (e) {
      widget.onShowMessage('Failed: $e', isError: true);
    }
  }

  Future<void> _openEditAreaDialog(AreaModel a) async {
    final nameCtrl = TextEditingController(text: a.name);
    var free = a.isEffectivelyFree;
    final chargeCtrl = TextEditingController(
      text: free ? '0' : a.effectiveDeliveryCharge.toStringAsFixed(0),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDState) => AlertDialog(
          scrollable: true,
          title: const Text('Edit Area'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              const SizedBox(height: 10),
              TextField(
                controller: chargeCtrl,
                enabled: !free,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Charge (₹)'),
              ),
              CheckboxListTile(
                value: free,
                contentPadding: EdgeInsets.zero,
                title: const Text('Free Delivery'),
                onChanged: (v) => setDState(() {
                  free = v == true;
                  if (free) chargeCtrl.text = '0';
                }),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dCtx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    final newName = nameCtrl.text.trim();
    final parsed = _parseCharge(free, chargeCtrl.text);
    nameCtrl.dispose();
    chargeCtrl.dispose();

    if (saved != true) return;
    if (newName.isEmpty || parsed == null) {
      widget.onShowMessage('Invalid area details.', isError: true);
      return;
    }
    try {
      await widget.viewModel.editArea(
        a.id,
        name: newName,
        freeDelivery: parsed <= 0,
        deliveryCharge: parsed,
      );
      widget.onShowMessage('Area updated!');
    } catch (e) {
      widget.onShowMessage('Update failed: $e', isError: true);
    }
  }

  Future<void> _deleteArea(AreaModel a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Area'),
        content: Text('Delete "${a.name}"?'),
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
      await widget.viewModel.deleteArea(a.id);
      widget.onShowMessage('Area deleted.');
    } catch (e) {
      widget.onShowMessage('Delete failed: $e', isError: true);
    }
  }

  double? _parseCharge(bool isFree, String raw) {
    if (isFree) return 0.0;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final val = double.tryParse(trimmed);
    if (val == null || !val.isFinite || val < 0) return null;
    return (val * 100).roundToDouble() / 100;
  }
}
