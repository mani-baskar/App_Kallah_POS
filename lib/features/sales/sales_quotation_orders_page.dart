import 'package:flutter/material.dart';

/// Kept separate from posted sales until a durable quotation/order schema
/// and an approved conversion policy exist. Never disguise quotes as bills.
class SalesQuotationOrdersPage extends StatelessWidget {
  const SalesQuotationOrdersPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      Text('Quotations & Orders',
          style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const Card(child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ListTile(leading: Icon(Icons.request_quote_outlined),
            title: Text('Quotation / Estimate'),
            subtitle: Text('A draft price offer is not a posted sale.')),
          ListTile(leading: Icon(Icons.description_outlined),
            title: Text('Proforma Invoice'),
            subtitle: Text('No payment or stock movement before conversion.')),
          ListTile(leading: Icon(Icons.shopping_bag_outlined),
            title: Text('Sales Order Conversion'),
            subtitle: Text('Orders & Tables owns operational order status.')),
        ]),
      )),
      const SizedBox(height: 12),
      const Text('Not available for saving yet. Current pos_sales supports '
          'DRAFT, OPEN, POSTED and VOID but has no quotation/proforma '
          'document type, expiry or conversion reference. Enabling durable '
          'quotations needs a separately approved schema and workflow.'),
    ],
  );
}
