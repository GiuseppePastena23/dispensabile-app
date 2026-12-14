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

  test('nomi a sinistra e importi a destra sulla stessa riga', () {
    final text = mergeReceiptRows([
      (top: 0, bottom: 10, left: 0, text: 'PANE'),
      (top: 0, bottom: 10, left: 100, text: '1,80'),
      (top: 12, bottom: 22, left: 0, text: 'TOTALE COMPLESSIVO'),
      (top: 12, bottom: 22, left: 100, text: '27,47'),
      (top: 24, bottom: 34, left: 0, text: 'CONTANTE'),
      (top: 24, bottom: 34, left: 100, text: '30,00'),
    ]);
    expect(text, 'PANE 1,80\nTOTALE COMPLESSIVO 27,47\nCONTANTE 30,00');
    expect(parseReceipt(text).total, 27.47);
  });
}
