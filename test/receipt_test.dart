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
}
