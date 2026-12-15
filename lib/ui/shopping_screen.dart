import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/aisles.dart';
import '../logic/baseboard_bars.dart';
import '../logic/inventory.dart';
import '../logic/room_shopping.dart';
import '../logic/shopping.dart';
import '../logic/worksite.dart';
import '../state/worksites_controller.dart';
import 'budget_schedule_card.dart';
import 'estimate_pdf.dart';
import 'delivery_card.dart';
import 'aisle_label.dart';
import 'expenses_section.dart';
import 'extra_items_card.dart';
import 'guide_view.dart';
import 'photos.dart';
import 'purchase_check_card.dart';
import 'shopping_line_card.dart';
import 'shopping_texts.dart';
import 'store_compare_screen.dart';
import 'worksite_pdf.dart';
import 'theme.dart';

/// Liste de courses du chantier, prix et total, envoi et impression.
class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({
    super.key,
    required this.controller,
    required this.worksiteId,
    this.photos,
    this.now,
  });

  final WorksitesController controller;
  final String worksiteId;

  /// Photo des tickets ; remplaçable dans les tests.
  final PhotoTaker? photos;

  /// Mois de départ de l'échéancier ; aujourd'hui si absent, fixé dans les tests.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vWorksite = controller.worksite(worksiteId);
        if (vWorksite == null) {
          return const Scaffold();
        }
        final vLines = shoppingList(vWorksite);
        final vPurchases = worksitePurchases(vWorksite);
        final vTools = worksiteMissingTools(vWorksite);

        return Scaffold(
          appBar: AppBar(
            title: Text(vText.shoppingTitle),
            actions: [
              IconButton(
                tooltip: vText.storeCompareTitle,
                icon: const Icon(Icons.compare_arrows),
                onPressed: () => Navigator.push(
                  pContext,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        StoreCompareScreen(controller: controller, worksiteId: worksiteId),
                  ),
                ),
              ),
              IconButton(
                tooltip: vText.shortListShare,
                icon: const Icon(Icons.sms_outlined),
                onPressed: vLines.isEmpty
                    ? null
                    : () => SharePlus.instance.share(
                        ShareParams(text: shortShoppingText(vText, vWorksite)),
                      ),
              ),
              IconButton(
                tooltip: vText.shareList,
                icon: const Icon(Icons.share),
                onPressed: vLines.isEmpty && vPurchases.isEmpty
                    ? null
                    : () => SharePlus.instance.share(
                        ShareParams(text: shoppingText(vText, vWorksite)),
                      ),
              ),
              IconButton(
                tooltip: vText.estimatePdf,
                icon: const Icon(Icons.request_quote_outlined),
                onPressed: vLines.isEmpty
                    ? null
                    : () => Printing.layoutPdf(
                        name: vWorksite.name,
                        onLayout: (_) =>
                            buildEstimatePdf(vText, vWorksite, pToday: now ?? DateTime.now()),
                      ),
              ),
              IconButton(
                tooltip: vText.printSheet,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => Printing.layoutPdf(
                  name: vWorksite.name,
                  onLayout: (_) => buildWorksitePdf(vText, vWorksite),
                ),
              ),
            ],
          ),
          body: vLines.isEmpty && vPurchases.isEmpty && vWorksite.extras.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(vText.shoppingEmpty, textAlign: TextAlign.center),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BigFigure(vText.budgetTotal(formatEuros(budgetTotal(vLines)))),
                          if (budgetIncomplete(vLines)) Text(vText.budgetIncomplete),
                          EstimateNote(vText.estimateFromPrices),
                          _SharedOffcuts(worksite: vWorksite, controller: controller),
                        ],
                      ),
                    ),
                    PurchaseCheckCard(worksite: vWorksite),
                    if (shoppingByRoom(vWorksite).length > 1)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: ExpansionTile(
                          title: Text(vText.roomShoppingTitle),
                          children: [
                            for (final vRoom in shoppingByRoom(vWorksite))
                              ExpansionTile(
                                title: Text(
                                  vText.roomShoppingRoom(vRoom.room.name, formatEuros(vRoom.cost)),
                                ),
                                children: [
                                  for (final vLine in vRoom.lines)
                                    ListTile(
                                      dense: true,
                                      title: Text(itemLabel(vText, vLine.item)),
                                      trailing: Text('${vLine.quantity}'),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    if (vWorksite.extras.isNotEmpty)
                      ExtraItemsCard(worksite: vWorksite, onChanged: controller.updateWorksite),
                    ExpensesSection(
                      worksite: vWorksite,
                      planned: budgetTotal(vLines),
                      onChanged: controller.updateWorksite,
                      photos: photos,
                    ),
                    BudgetScheduleCard(
                      worksite: vWorksite,
                      planned: budgetTotal(vLines),
                      onChanged: controller.updateWorksite,
                      now: now,
                    ),
                    DeliveryCard(
                      worksite: vWorksite,
                      lines: vLines,
                      onChanged: controller.updateWorksite,
                    ),
                    if (leftoverStock(vWorksite) case final vLeft when vLeft.isNotEmpty)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.inventory_outlined),
                          title: Text(vText.leftoverTitle),
                          subtitle: Text(
                            [
                              for (final vEntry in vLeft.entries)
                                vText.leftoverLine(itemLabel(vText, vEntry.key), vEntry.value),
                              vText.leftoverHint,
                            ].join('\n'),
                          ),
                        ),
                      ),
                    for (final vGroup in groupByAisle(vLines, vWorksite.stores)) ...[
                      ListTile(
                        leading: Icon(
                          vGroup.aisle == null
                              ? Icons.storefront_outlined
                              : Icons.signpost_outlined,
                        ),
                        title: Text(
                          vGroup.aisle == null ? vGroup.store : aisleLabel(vText, vGroup.aisle!),
                          style: Theme.of(pContext).textTheme.titleMedium,
                        ),
                      ),
                      for (final vLine in vGroup.lines)
                        ShoppingLineCard(
                          line: vLine,
                          worksite: vWorksite,
                          onChanged: controller.updateWorksite,
                        ),
                    ],
                    if (vTools.isNotEmpty)
                      ListTile(
                        title: Text(
                          vText.toolsToGet,
                          style: Theme.of(pContext).textTheme.titleMedium,
                        ),
                      ),
                    for (final vTool in vTools)
                      ListTile(
                        leading: Icon(toolIcon(vTool)),
                        title: Text(toolLabel(vText, vTool)),
                      ),
                    if (vPurchases.isNotEmpty)
                      ListTile(
                        title: Text(
                          vText.touchUpsToBuyTitle,
                          style: Theme.of(pContext).textTheme.titleMedium,
                        ),
                      ),
                    for (final vPurchase in vPurchases)
                      ListTile(
                        leading: const Icon(Icons.shopping_cart_outlined),
                        title: Text(vPurchase.item),
                        subtitle: Text(vPurchase.room),
                      ),
                  ],
                ),
        );
      },
    );
  }
}

/// Plinthes de plusieurs pièces : partager les chutes réduit le nombre de barres à acheter. Le
/// réglage n'apparaît que quand il y gagne au moins une barre, ou quand il est déjà actif.
class _SharedOffcuts extends StatelessWidget {
  const _SharedOffcuts({required this.worksite, required this.controller});

  final Worksite worksite;
  final WorksitesController controller;

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);
    final vBars = worksiteBaseboardBars(worksite);
    if (vBars.shared >= vBars.separate && !worksite.shareBaseboardOffcuts) {
      return const SizedBox.shrink();
    }

    return SwitchListTile(
      key: const Key('share-offcuts'),
      contentPadding: EdgeInsets.zero,
      secondary: const Icon(Icons.recycling),
      title: Text(vText.shareOffcuts),
      subtitle: Text(vText.shareOffcutsHelp(vBars.shared, vBars.separate)),
      value: worksite.shareBaseboardOffcuts,
      onChanged: (pOn) =>
          controller.updateWorksite(worksite.copyWith(shareBaseboardOffcuts: pOn)),
    );
  }
}
