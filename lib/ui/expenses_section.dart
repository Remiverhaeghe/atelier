import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/chantier_exchange.dart';
import '../logic/expenses.dart';
import '../logic/goals.dart';
import '../logic/receipt.dart';
import '../logic/room_shopping.dart';
import '../logic/shopping.dart';
import '../logic/units.dart';
import '../logic/worksite.dart';
import '../storage/photo_store.dart';
import 'climate_screen.dart' show TextFilePicker, pickTextFile;
import 'photos.dart';
import 'share_file.dart';
import 'shopping_texts.dart';
import 'theme.dart';

/// Dépenses réelles sous le budget prévu : total payé, reste, liste des achats et tickets.
class ExpensesSection extends StatelessWidget {
  const ExpensesSection({
    super.key,
    required this.worksite,
    required this.planned,
    required this.onChanged,
    this.photos,
    this.pickFile,
    this.saveFile,
    this.now,
  });

  final Worksite worksite;

  /// Budget prévu par la liste de courses.
  final double planned;
  final ValueChanged<Worksite> onChanged;
  final PhotoTaker? photos;

  /// Choix du fichier de Home à reprendre, et envoi du fichier pour Home (remplaçables en test).
  final TextFilePicker? pickFile;
  final Future<void> Function(String name, String content)? saveFile;

  /// Horloge pour dater l'envoi.
  final DateTime Function()? now;

  Future<void> _exportHome(BuildContext pContext) {
    final vText = AppLocalizations.of(pContext);
    final vContent = chantierExportJson(
      worksite.expenses,
      planned,
      (now ?? DateTime.now)(),
      pShopping: shoppingByRoom(worksite),
      pLabel: (pItem) => itemLabel(vText, pItem),
    );
    final vSave = saveFile;

    return vSave == null
        ? shareTextFile('atelier-chantier.json', vContent)
        : vSave('atelier-chantier.json', vContent);
  }

  Future<void> _importHome(BuildContext pContext) async {
    final vText = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vRaw = await (pickFile ?? pickTextFile)();
    if (vRaw == null) {
      return;
    }
    final vIncoming = parseChantierExpenses(vRaw);
    // Un message encore affiché retarderait celui-ci de plusieurs secondes
    vMessenger.hideCurrentSnackBar();
    if (vIncoming == null) {
      vMessenger.showSnackBar(SnackBar(content: Text(vText.expenseImportBad)));

      return;
    }
    final vMerged = mergeExpenses(worksite.expenses, vIncoming);
    if (vMerged.added > 0) {
      onChanged(worksite.copyWith(expenses: vMerged.expenses));
    }
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(
          vMerged.added > 0
              ? vText.expenseImportedHome(vMerged.added)
              : vText.expenseImportNothingNew,
        ),
      ),
    );
  }

  Future<void> _add(BuildContext pContext) async {
    final vExpense = await showDialog<Expense>(
      context: pContext,
      builder: (_) => _ExpenseDialog(photos: photos ?? takePhoto, bought: worksite.bought),
    );
    if (vExpense != null) {
      onChanged(worksite.copyWith(expenses: [...worksite.expenses, vExpense]));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);
    final vTheme = Theme.of(context);
    final vLeft = budgetLeft(planned, worksite.expenses);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vText.expensesTitle, style: vTheme.textTheme.titleMedium),
            IconLine(
              Icons.payments_outlined,
              vText.expensesSpent(formatEuros(spentTotal(worksite.expenses))),
            ),
            IconLine(
              vLeft < 0 ? Icons.warning_amber : Icons.savings_outlined,
              vLeft < 0
                  ? vText.expensesOver(formatEuros(-vLeft))
                  : vText.expensesLeft(formatEuros(vLeft)),
              color: vLeft < 0 ? vTheme.colorScheme.error : null,
            ),
            for (final vExpense in byDate(worksite.expenses))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: vExpense.receiptPath == null
                    ? const Icon(Icons.receipt_long_outlined)
                    : GestureDetector(
                        onTap: () => showPhoto(context, vExpense.receiptPath!),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image(
                            image: photoProvider(vExpense.receiptPath!),
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.receipt_long_outlined),
                          ),
                        ),
                      ),
                title: Text(vExpense.label),
                subtitle: Text(vExpense.date),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(vText.euros(formatEuros(vExpense.amount))),
                    IconButton(
                      tooltip: vText.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => onChanged(
                        worksite.copyWith(
                          expenses: [
                            for (final vOther in worksite.expenses)
                              if (vOther.id != vExpense.id) vOther,
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add),
              label: Text(vText.expenseAdd),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  key: const Key('expense-export-home'),
                  onPressed: () => _exportHome(context),
                  icon: const Icon(Icons.upload_file),
                  label: Text(vText.expenseExportHome),
                ),
                TextButton.icon(
                  key: const Key('expense-import-home'),
                  onPressed: () => _importHome(context),
                  icon: const Icon(Icons.download),
                  label: Text(vText.expenseImportHome),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog({required this.photos, required this.bought});

  final PhotoTaker photos;

  /// Articles cochés dans les courses, à relier au ticket.
  final List<String> bought;

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  final _id = DateTime.now().microsecondsSinceEpoch.toString();
  String? _receipt;
  String? _error;
  String? _date;
  final _items = <String>{};

  /// Texte du ticket copié depuis la photo : on remplit ce qu'on a su lire.
  Future<void> _paste() async {
    final vText = AppLocalizations.of(context);
    final vData = await Clipboard.getData(Clipboard.kTextPlain);
    final vReading = readReceipt(vData?.text ?? '');
    if (!mounted) {
      return;
    }
    setState(() {
      if (vReading.store != null && _label.text.trim().isEmpty) {
        _label.text = vReading.store!;
      }
      if (vReading.total != null) {
        _amount.text = formatEuros(vReading.total!);
      }
      _date = vReading.date;
      _error = vReading.total == null ? vText.receiptUnread : null;
    });
  }

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final vText = AppLocalizations.of(context);
    final vAmount = parseDecimal(_amount.text);
    if (_label.text.trim().isEmpty || vAmount == null) {
      setState(() => _error = vText.expenseInvalid);
      return;
    }
    Navigator.pop(
      context,
      Expense(
        id: _id,
        label: _label.text.trim(),
        amount: vAmount,
        date: _date ?? goalDate(DateTime.now()),
        receiptPath: _receipt,
        items: _items.toList()..sort(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(vText.expenseAdd),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _label,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: vText.expenseLabel),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: vText.expenseAmount, errorText: _error),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste),
              label: Text(vText.receiptPaste),
            ),
            if (_date != null) Text(vText.receiptDate(_date!)),
            Text(vText.receiptHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final vPath = await widget.photos(_id);
                if (vPath != null) {
                  setState(() => _receipt = vPath);
                }
              },
              icon: Icon(_receipt == null ? Icons.photo_camera_outlined : Icons.check),
              label: Text(_receipt == null ? vText.expenseReceipt : vText.expenseReceiptTaken),
            ),
            if (widget.bought.isNotEmpty) ...[
              const SizedBox(height: 10),
              Align(alignment: Alignment.centerLeft, child: Text(vText.expenseItems)),
              Wrap(
                spacing: 6,
                children: [
                  for (final vItem in widget.bought)
                    FilterChip(
                      label: Text(_itemName(vText, vItem)),
                      selected: _items.contains(vItem),
                      onSelected: (pOn) =>
                          setState(() => pOn ? _items.add(vItem) : _items.remove(vItem)),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(vText.cancel)),
        FilledButton(onPressed: _submit, child: Text(vText.save)),
      ],
    );
  }
}

/// Nom affiché d'un article des courses, ou son nom brut s'il n'est plus connu.
String _itemName(AppLocalizations pText, String pItem) {
  final vKnown = ShoppingItem.values.asNameMap()[pItem];

  return vKnown == null ? pItem : itemLabel(pText, vKnown);
}
