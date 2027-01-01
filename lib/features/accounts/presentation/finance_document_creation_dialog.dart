import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/models/project.dart';

Future<String?> showFinanceDocumentCreationDialog(
  BuildContext context, {
  required String companyId,
  required String memberUid,
  required String kind,
  required List<Project> projects,
  String? initialProjectId,
}) async {
  final parentContext = context;
  final partyName = TextEditingController();
  final partyGstin = TextEditingController();
  final description = TextEditingController();
  final taxableValue = TextEditingController();
  final gstRate = TextEditingController(text: '18');
  final placeOfSupply = TextEditingController();
  var interstate = false;
  var selectedProjectId = projects.any(
    (project) => project.projectId == initialProjectId,
  )
      ? initialProjectId
      : null;
  String? validationError;

  final documentLabel = switch (kind) {
    'invoice' => 'Sales invoice',
    'purchaseOrder' => 'Purchase order',
    'bill' => 'Supplier bill',
    _ => throw ArgumentError.value(kind, 'kind', 'Unsupported finance type'),
  };

  try {
    return await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text('Create $documentLabel'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String?>(
                    initialValue: selectedProjectId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Link to project (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('No project'),
                      ),
                      ...projects.map(
                        (project) => DropdownMenuItem<String?>(
                          value: project.projectId,
                          child: Text(
                            project.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => selectedProjectId = value),
                  ),
                  TextField(
                    controller: partyName,
                    decoration: const InputDecoration(
                      labelText: 'Customer / supplier name',
                    ),
                  ),
                  TextField(
                    controller: partyGstin,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Customer / supplier GSTIN (optional)',
                    ),
                  ),
                  TextField(
                    controller: placeOfSupply,
                    decoration: const InputDecoration(
                      labelText: 'Place of supply / state',
                    ),
                  ),
                  TextField(
                    controller: description,
                    decoration: const InputDecoration(
                      labelText: 'Item / service description',
                    ),
                  ),
                  TextField(
                    controller: taxableValue,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Taxable value (INR)',
                    ),
                  ),
                  TextField(
                    controller: gstRate,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'GST rate (%)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Inter-state supply (IGST)'),
                    value: interstate,
                    onChanged: (value) =>
                        setDialogState(() => interstate = value),
                  ),
                  if (validationError != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        validationError!,
                        style: const TextStyle(color: Color(0xFFB42318)),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final taxableInput = double.tryParse(taxableValue.text.trim());
                final rate = double.tryParse(gstRate.text.trim());
                if (partyName.text.trim().isEmpty ||
                    description.text.trim().isEmpty ||
                    placeOfSupply.text.trim().isEmpty ||
                    taxableInput == null ||
                    taxableInput <= 0 ||
                    rate == null ||
                    rate < 0 ||
                    rate > 100) {
                  setDialogState(() {
                    validationError =
                        'Enter a party, description, place of supply, a positive taxable value, and a valid GST rate.';
                  });
                  return;
                }

                final project = projects.where(
                  (item) => item.projectId == selectedProjectId,
                );
                final linkedProject = project.isEmpty ? null : project.first;
                final taxable = _roundMoney(taxableInput);
                final gst = _roundMoney(taxable * rate / 100);
                final cgst = interstate ? 0.0 : _roundMoney(gst / 2);
                final sgst = interstate ? 0.0 : gst - cgst;
                final igst = interstate ? gst : 0.0;
                final now = DateTime.now();
                final docRef = FirebaseFirestore.instance
                    .collection('companies/$companyId/financialDocuments')
                    .doc();
                final prefix = switch (kind) {
                  'invoice' => 'INV',
                  'purchaseOrder' => 'PO',
                  _ => 'BILL',
                };
                final number =
                    '$prefix-${DateFormat('yyyyMMdd').format(now)}-${docRef.id.substring(0, 6).toUpperCase()}';

                try {
                  await docRef.set({
                    'kind': kind,
                    'number': number,
                    'partyName': partyName.text.trim(),
                    'partyGstin': partyGstin.text.trim().toUpperCase(),
                    'description': description.text.trim(),
                    'placeOfSupply': placeOfSupply.text.trim(),
                    'taxableValue': taxable,
                    'gstRate': rate,
                    'cgst': cgst,
                    'sgst': sgst,
                    'igst': igst,
                    'taxTotal': gst,
                    'total': taxable + gst,
                    'supplyType': interstate ? 'interstate' : 'intrastate',
                    'status': kind == 'purchaseOrder' ? 'draft' : 'unpaid',
                    'issueDate': DateFormat('yyyy-MM-dd').format(now),
                    'createdBy': memberUid,
                    'createdAt': FieldValue.serverTimestamp(),
                    'updatedAt': FieldValue.serverTimestamp(),
                    if (linkedProject != null) ...{
                      'projectId': linkedProject.projectId,
                      'projectName': linkedProject.name,
                    },
                  });
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext, number);
                  }
                  if (parentContext.mounted) {
                    ScaffoldMessenger.of(parentContext).showSnackBar(
                      SnackBar(content: Text('$number created and saved.')),
                    );
                  }
                } catch (error) {
                  setDialogState(() {
                    validationError = 'Could not save this document: $error';
                  });
                }
              },
              child: const Text('Save document'),
            ),
          ],
        ),
      ),
    );
  } finally {
    partyName.dispose();
    partyGstin.dispose();
    description.dispose();
    taxableValue.dispose();
    gstRate.dispose();
    placeOfSupply.dispose();
  }
}

double _roundMoney(double value) => (value * 100).roundToDouble() / 100;
