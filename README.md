# Dispensabile — app Flutter

App per telefono e web: dispensa, pasti, spesa e acqua. Usa le API del server Node di `Spesa-App`.

## Cosa c'è

- **Oggi**: contatore acqua con quantità rapide, riepilogo calorie e macro, menu del giorno, scorciatoie a Dispensa e Spesa, pulsanti "Prodotto" e "Pasto".
- **Dispensa**: elenco, ricerca, aggiunta in tre passi, rettifica della scorta.
- **Diario**: pasti del giorno, modifica della data, aggiunta e rimozione.
- **Spesa**: lista automatica e manuale, "comprato" con grammi.
- **Acqua**: pagina con obiettivo, bicchiere e bottiglia modificabili.
- **Impostazioni**: indirizzo del server, colore principale, colore secondario, tema chiaro/scuro/automatico, blocco con PIN.

## Avvio

Serve Flutter 3.50 o superiore.

```bash
flutter pub get
flutter run -d chrome       # web
flutter run -d android      # telefono collegato
```

## Indirizzi

- Sul web l'app usa la stessa pagina del server: lascia vuoto l'indirizzo.
- Su Android scrivi l'indirizzo del server, per esempio `http://192.168.1.108:3000` o il link `https://...trycloudflare.com`.
- Il PIN è lo stesso del server. Il primo accesso crea la sessione, che resta valida.

## Build

```bash
flutter build web           # cartella build/web
flutter build apk --release # cartella build/app/outputs/flutter-apk
```

Su Windows serve un JDK 17 completo (Temurin). Il JRE non basta.

## Note

- La fotocamera del browser richiede `https`. Il server manda `Permissions-Policy: camera=(self)`.
- Il backend non ha CORS: per il web, servi la build Flutter dallo stesso server Node.
