# Bilinguo

Giochi per imparare l'inglese. Funziona offline, senza pubblicità e senza pagamenti.

## Installare l'app

Dal browser del telefono Android: [scarica Bilinguo.apk](https://github.com/spadoniluca/bilinguo/raw/apk/Bilinguo.apk), poi apri il file e consenti l'installazione.
L'APK sta nel ramo `apk`, separato da `main`, e si sostituisce a ogni nuova versione.

## Primo avvio

Dentro questa cartella (il nome deve restare `bilinguo`):

```
flutter create --org com.spadoniluca --platforms=android .
flutter pub get
flutter analyze
flutter test
flutter run
```

`flutter create` aggiunge i file Android mancanti e non sovrascrive quelli già presenti.

## APK

```
flutter build apk --release
```

Il file esce in `build/app/outputs/flutter-apk/app-release.apk`.

## Aggiornare le frasi senza rifare l'APK

L'app legge da GitHub, ramo `main`, la cartella `assets/content`. Il repository deve essere pubblico.

1. Modifica `assets/content/phrases.json`.
2. Alza di uno `version` in `phrases.json` **e** in `version.json`.
3. Fai commit e push su `main`.

L'app controlla a ogni avvio, oppure con il pulsante in alto a destra. GitHub può impiegare qualche minuto a mostrare la versione nuova.
Se il file è rotto o manca la rete, restano le frasi di prima.

## Voce

Usa il motore vocale di Android e solo le voci inglesi già installate nel telefono. Nessun testo va in rete.

## Minuti premio

I punti di tutti i giochi si sommano e diventano minuti di telefono, che si usano dalla schermata "My minutes". Contano solo le partite finite.
L'app tiene il conto e segna quando i minuti sono stati usati, ma non blocca e non sblocca le altre app.

Le regole stanno in `phrases.json`, alla voce `rewards`, e si aggiornano come le frasi: `pointsPerMinute` (punti per un minuto) e `maxMinutesPerDay` (minuti che si possono guadagnare in un giorno).

## Lingua

L'interfaccia è in inglese: anche le etichette fanno parte dell'esercizio. In italiano restano solo le traduzioni e gli aiuti.

## Dove sono le cose

- `lib/core`: frasi, aggiornamento, voce, record
- `lib/games/game_catalog.dart`: elenco dei giochi; uno nuovo si collega qui
- `lib/games/runner`: la corsa con le corsie; usa le parole (`words`) di `phrases.json`
- `lib/games/falling`: la pioggia di parole; usa le frasi (`phrases`) di `phrases.json`
- `lib/games/duel`: la sfida a due; usa le frasi con immagine (`pictures`) di `phrases.json`, almeno 4 per argomento
- `lib/games/egypt`: la tomba del faraone; usa gli enigmi (`enigmas`) di `phrases.json`. Ogni partita pesca un enigma per stanza (`room`)
- `lib/games/shared`: punteggio e schermata finale, comuni a tutti i giochi
- `lib/games/pizza`: il primo gioco (regole in `pizza_engine.dart`, schermata in `pizza_screen.dart`)
- `test`: prove automatiche
