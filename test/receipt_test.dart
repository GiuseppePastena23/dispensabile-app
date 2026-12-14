import 'package:dispensabile/receipt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('totale complessivo con negozio', () {
    final receipt = parseReceipt('SUPERMERCATO ROSSI\nVIA ROMA 1\nTOTALE COMPLESSIVO 45,30');
    expect(receipt.total, 45.30);
    expect(receipt.store, 'SUPERMERCATO ROSSI');
  });

  test('totale abbreviato', () {
    expect(parseReceipt('TOT. 12,90').total, 12.90);
  });

  test('importo con separatore delle migliaia', () {
    expect(parseReceipt('TOTALE 1.234,56').total, 1234.56);
  });

  test('TOTALE ARTICOLI non è il totale', () {
    expect(parseReceipt('TOTALE ARTICOLI 5\nTOTALE 12,50').total, 12.50);
  });

  test('il resto non conta', () {
    expect(parseReceipt('RESTO 3,10\nTOTALE 18,90').total, 18.90);
  });

  test('euro prima dell importo', () {
    expect(parseReceipt('TOTALE € 7,00').total, 7.00);
  });

  test('senza TOTALE prendo il numero più alto', () {
    expect(parseReceipt('PANE 2,50\nLATTE 1,20').total, 2.50);
  });

  test('riga unita con il contante', () {
    expect(parseReceipt('TOTALE COMPLESSIVO 27,47 30,00').total, 27.47);
  });

  test('TOTALE COMPLESSIVO vince sugli altri totali', () {
    expect(parseReceipt('TOTALE COMPLESSIVO 27,47\nTOTALE 30,00').total, 27.47);
  });

  test('contante letto come totale non batte il COMPLESSIVO', () {
    expect(parseReceipt('TOTALE COMPLESSIVO 27,47\nRESTO 2,53\nTOTALE 30,00').total, 27.47);
  });

  test('scontrino vero: totale con "di cui IVA" sulla stessa riga', () {
    expect(parseReceipt('TOTALE COMPLESSIVO di cui IVA 31,09 2,43').total, 31.09);
  });

  test('scontrino vero: contante e resto dopo il totale', () {
    final text = 'TOTALE COMPLESSIVO 21,46\ndi cui IVA 1,40\nPagamento contante 51,50\n'
        'Resto 30,05\nImporto pagato 21,45';
    expect(parseReceipt(text).total, 21.46);
  });

  test('scontrino vero: totale 5,05 con resto', () {
    expect(parseReceipt('TOTALE COMPLESSIVO 5,05\ndi cui IVA 0,00\nResto 5,00').total, 5.05);
  });

  test('nomi a sinistra e importi a destra sulla stessa riga', () {
    final text = mergeReceiptRows([
      (top: 0, bottom: 10, left: 0, right: 40, text: 'PANE'),
      (top: 0, bottom: 10, left: 100, right: 140, text: '1,80'),
      (top: 12, bottom: 22, left: 0, right: 160, text: 'TOTALE COMPLESSIVO'),
      (top: 12, bottom: 22, left: 100, right: 140, text: '27,47'),
      (top: 24, bottom: 34, left: 0, right: 90, text: 'CONTANTE'),
      (top: 24, bottom: 34, left: 100, right: 140, text: '30,00'),
    ]);
    expect(text, 'PANE 1,80\nTOTALE COMPLESSIVO 27,47\nCONTANTE 30,00');
    expect(parseReceipt(text).total, 27.47);
  });

  test('scontrino vero: contante più in basso, prendo il totale per posizione', () {
    final rows = <TextRow>[
      (top: 400, bottom: 414, left: 100, right: 260, text: 'TOTALE COMPLESSIVO'),
      (top: 400, bottom: 414, left: 700, right: 760, text: '5,05'),
      (top: 430, bottom: 444, left: 100, right: 280, text: 'Pagamento contante'),
      (top: 430, bottom: 444, left: 700, right: 760, text: '10,05'),
      (top: 460, bottom: 474, left: 100, right: 160, text: 'Resto'),
      (top: 460, bottom: 474, left: 700, right: 760, text: '5,00'),
    ];
    expect(parseReceiptRows(rows).total, 5.05);
  });

  test('prodotti: tolgo prezzi, IVA e righe di totale', () {
    final items = parseReceiptItems([
      'PANE INTEGRALE 10,0% 1,80',
      'LATTE PS 1L 10,0% 1,29',
      'TOTALE COMPLESSIVO di cui IVA 31,09 2,43',
      'Pagamento contante 51,50',
      'DOCUMENTO COMMERCIALE',
    ]);
    expect(items, contains('PANE INTEGRALE'));
    expect(items, contains('LATTE PS 1L'));
    expect(items.any((name) => name.toUpperCase().contains('TOTALE')), isFalse);
    expect(items.length, 2);
  });

  test('prodotti: il negozio sopra DESCRIZIONE non entra', () {
    final items = parseReceiptItems([
      'Sole365',
      'AP COMMERCIALE S.R.L.',
      'DESCRIZIONE IVA PREZZO(E)',
      'PANE INTEGRALE',
      'LATTE PS 1L',
    ]);
    expect(items, ['PANE INTEGRALE', 'LATTE PS 1L']);
  });

  test('negozio: riconosco il nome salvato, anche letto male', () {
    final known = ['SUPERMERCATO ROSSI S.R.L.', 'Conad', 'Sole365'];
    expect(matchStore(['weilll', 'C O N A D', 'VIA SAN GIOVANNI'], known), 'Conad');
    expect(matchStore(['Soles', 'Sole36s SI PI Tra'], known), 'Sole365');
    expect(matchStore(['weilll', 'VIA ROMA 1'], known), isNull);
  });

  test('scontrino vero: TOT.SC. non è il totale', () {
    final rows = <TextRow>[
      (top: 300, bottom: 314, left: 100, right: 160, text: 'TOT.SC.'),
      (top: 300, bottom: 314, left: 400, right: 460, text: '1,20'),
      (top: 400, bottom: 414, left: 100, right: 260, text: 'TOTALE COMPLESSIVO'),
      (top: 400, bottom: 414, left: 700, right: 760, text: '5,05'),
    ];
    expect(parseReceiptRows(rows).total, 5.05);
  });

  test('prezzi dei prodotti dalla stessa riga', () {
    final items = parseReceiptProducts([
      'SUPERMERCATO ROSSI',
      'DESCRIZIONE IVA PREZZO(E)',
      'PANE INTEGRALE 1,80',
      'LATTE PS 1L 1,29',
      'TOTALE COMPLESSIVO 3,09',
    ]);
    expect(items.length, 2);
    expect(items[0].name, 'PANE INTEGRALE');
    expect(items[0].price, 1.80);
    expect(items[1].name, 'LATTE PS 1L');
    expect(items[1].price, 1.29);
  });

  test('prodotto senza prezzo: il prezzo resta vuoto', () {
    final items = parseReceiptProducts(['DESCRIZIONE', 'PANE INTEGRALE']);
    expect(items.single.name, 'PANE INTEGRALE');
    expect(items.single.price, isNull);
  });

  test('con IVA sulla riga il prezzo è l\'ultimo importo', () {
    final items = parseReceiptProducts(['DESCRIZIONE', 'PANE INTEGRALE 10,0% 1,80']);
    expect(items.single.name, 'PANE INTEGRALE');
    expect(items.single.price, 1.80);
  });

  test('due righe che si toccano appena non si uniscono', () {
    final rows = <TextRow>[
      (top: 0, bottom: 30, left: 0, right: 200, text: 'PANE INTEGRALE'),
      (top: 28, bottom: 58, left: 0, right: 200, text: 'LATTE PS 1L'),
    ];
    expect(mergeReceiptRows(rows), 'PANE INTEGRALE\nLATTE PS 1L');
  });

  test('nome e prezzo dalla stessa riga, con la posizione', () {
    final rows = <TextRow>[
      (top: 0, bottom: 12, left: 100, right: 220, text: 'SUPERMERCATO ROSSI'),
      (top: 40, bottom: 52, left: 100, right: 300, text: 'DESCRIZIONE IVA PREZZO(E)'),
      (top: 60, bottom: 72, left: 100, right: 240, text: 'PANE INTEGRALE'),
      (top: 62, bottom: 74, left: 700, right: 760, text: '1,80'),
      (top: 82, bottom: 94, left: 100, right: 200, text: 'LATTE PS'),
      (top: 84, bottom: 96, left: 700, right: 760, text: '1,29'),
      (top: 200, bottom: 212, left: 100, right: 280, text: 'TOTALE COMPLESSIVO'),
      (top: 200, bottom: 212, left: 700, right: 760, text: '3,09'),
    ];
    final items = parseReceiptProductsFromRows(rows);
    expect(items.length, 2);
    expect(items[0].name, 'PANE INTEGRALE');
    expect(items[0].price, 1.80);
    expect(items[1].name, 'LATTE PS');
    expect(items[1].price, 1.29);
  });

  test('prezzo più in basso del nome: vale la posizione', () {
    final rows = <TextRow>[
      (top: 40, bottom: 52, left: 100, right: 300, text: 'DESCRIZIONE'),
      (top: 60, bottom: 72, left: 100, right: 240, text: 'PANE INTEGRALE'),
      (top: 74, bottom: 86, left: 700, right: 760, text: '1,80'),
      (top: 200, bottom: 212, left: 100, right: 280, text: 'TOTALE COMPLESSIVO'),
      (top: 200, bottom: 212, left: 700, right: 760, text: '3,09'),
    ];
    final items = parseReceiptProductsFromRows(rows);
    expect(items.single.name, 'PANE INTEGRALE');
    expect(items.single.price, 1.80);
  });

  test('il negozio sopra DESCRIZIONE non entra', () {
    final rows = <TextRow>[
      (top: 0, bottom: 12, left: 100, right: 240, text: 'Sole365'),
      (top: 40, bottom: 52, left: 100, right: 300, text: 'DESCRIZIONE'),
      (top: 60, bottom: 72, left: 100, right: 240, text: 'PANE'),
      (top: 62, bottom: 74, left: 700, right: 760, text: '1,80'),
    ];
    expect(parseReceiptProductsFromRows(rows).single.name, 'PANE');
  });

  test('nome del ritaglio con lo stesso prezzo', () {
    final renamed = renameItems(
      [const ReceiptItem('PANE INTEGR', 1.80), const ReceiptItem('LATTE PS 1L', 1.29)],
      ['PANE INTEGRALE', 'LATTE PS 1L'],
    );
    expect(renamed[0].name, 'PANE INTEGRALE');
    expect(renamed[0].price, 1.80);
    expect(renamed[1].price, 1.29);
  });

  test('se i nomi non combaciano, tengo quelli letti con i prezzi', () {
    final renamed = renameItems([const ReceiptItem('PANE', 1.80)], ['LATTE']);
    expect(renamed.single.name, 'PANE');
    expect(renamed.single.price, 1.80);
  });

  test('prezzo ricordato per un nome simile', () {
    final filled = fillKnownPrices(
      [const ReceiptItem('PANE INTEGRALE'), const ReceiptItem('LATTE PS 1L', 1.29)],
      {'PANE INTEGRALE': 1.80, 'PANE': 1.50},
    );
    expect(filled[0].price, 1.80);
    expect(filled[1].price, 1.29);
  });

  test('nome diverso: nessun prezzo ricordato', () {
    final filled = fillKnownPrices([const ReceiptItem('DETERSIVO')], {'PANE': 1.20});
    expect(filled.single.price, isNull);
  });

  test('stesso prodotto letto due volte: una riga e prezzi sommati', () {
    final merged = mergeSimilarProducts([
      const ReceiptItem('SDS FONDENTE 88%', 2.10),
      const ReceiptItem('SDS FONDENTE 88 D', 2.10),
    ]);
    expect(merged.length, 1);
    expect(merged.single.copies, 2);
    expect(merged.single.price, 4.20);
  });

  test('prodotti diversi restano separati', () {
    final merged = mergeSimilarProducts([
      const ReceiptItem('PANE INTEGRALE', 1.80),
      const ReceiptItem('LATTE PS 1L', 1.29),
    ]);
    expect(merged.length, 2);
    expect(merged.every((item) => item.copies == 1), isTrue);
  });

  test('se il prezzo manca, l\'unione non inventa', () {
    final merged = mergeSimilarProducts([
      const ReceiptItem('SDS FONDENTE 88%'),
      const ReceiptItem('SDS FONDENTE 88%'),
    ]);
    expect(merged.single.price, isNull);
    expect(merged.single.copies, 2);
  });

  test('il negozio non è un prodotto', () {
    final items = dropStoreLines(
      [const ReceiptItem('SUPERMERCATO ROSSI S.R.L.'), const ReceiptItem('PANE INTEGRALE', 1.8)],
      'SUPERMERCATO ROSSI',
    );
    expect(items.single.name, 'PANE INTEGRALE');
  });

  test('riga della carta fedeltà non è un prodotto', () {
    final items = parseReceiptProducts(['DESCRIZIONE', 'CARTA INSIEME 0227047238610', 'PANE 1,20']);
    expect(items.map((item) => item.name).toList(), ['PANE']);
  });

  test('scontrino vero: riga unita da ML Kit, vale la posizione', () {
    final rows = <TextRow>[
      (top: 490, bottom: 504, left: 100, right: 180, text: 'TOTALE'),
      (top: 490, bottom: 504, left: 700, right: 760, text: '21,46'),
      (top: 520, bottom: 534, left: 100, right: 260, text: 'contante'),
      (top: 520, bottom: 534, left: 700, right: 760, text: '51,50'),
    ];
    expect(parseReceiptRows(rows).total, 21.46);
  });
}
