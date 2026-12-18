# Gestionale Spese

App nativa per macOS (SwiftUI + Swift Charts) per tenere sotto controllo entrate, spese, budget e risparmi.
Tutti i dati restano sul Mac, con backup automatici locali.

## Funzionalità

- **Dashboard**: entrate, spese, risparmio e patrimonio del mese; flusso di cassa degli ultimi 12 mesi (passa sopra le barre per i dettagli), spese per categoria (ciambella interattiva), andamento del patrimonio, prossimi addebiti nei 30 giorni e stato dei budget.
- **Entrate**: registro di stipendio, fatture, bonus, dividendi, rimborsi… anche come voci ricorrenti (conteggiate in automatico ogni mese).
- **Spese**: mutuo/affitto, bollette, abbonamenti digitali, addebiti ricorrenti, carte di credito, assicurazioni, spesa, trasporti e altre categorie. Ricorrenza settimanale, mensile, bimestrale, trimestrale, semestrale o annuale, con data di fine opzionale.
- **Budget**: limite mensile per categoria, con avviso se spendi più velocemente di quanto passa il mese e suggerimento automatico in base agli ultimi 3 mesi.
- **Risparmi**: conti correnti, conti deposito, contanti, crypto, azioni, ETF, obbligazioni, fondi, fondo pensione, immobili. Ogni voce ha lo storico dei valori, il rendimento rispetto al capitale investito e un mini-grafico.
- **Dati e backup**: backup automatico giornaliero (conserva gli ultimi 30, configurabile), backup manuale, ripristino con copia di sicurezza, cartella dei backup personalizzabile (es. iCloud Drive o disco esterno), esportazione JSON e CSV per Excel/Numbers.
- **Impostazioni**: il tuo nome, usato dalla dashboard per salutarti in base all'orario (es. "Buongiorno Marco"), e aspetto chiaro, scuro o automatico. Ogni account utente del Mac ha i propri dati separati.

Scorciatoie: `⌘N` nuova spesa · `⇧⌘N` nuova entrata · `⌥⌘N` nuova voce di risparmio · `⇧⌘B` backup ora · `⌘,` impostazioni.

## Installazione

Serve macOS 14 o successivo e Xcode (o i Command Line Tools).

```bash
git clone https://github.com/marcopapale/gestionale-spese.git
cd gestionale-spese
./scripts/build-app.sh
```

L'app viene installata in `~/Applications/Gestionale Spese.app`. A fine compilazione la cartella `.build` viene cancellata per non occupare spazio (usa `KEEP_BUILD=1 ./scripts/build-app.sh` per tenerla).

Per aggiornare l'app: `git pull && ./scripts/build-app.sh`.

### Installare l'app su un altro Mac (DMG)

```bash
./scripts/make-dmg.sh
```

Crea `dist/Gestionale Spese.dmg`, che funziona su Mac Apple Silicon e Intel con macOS 14 o successivo. Sull'altro Mac non servono né Xcode né il codice:

1. Apri il DMG e trascina **Gestionale Spese** su **Applicazioni**.
2. Apri l'app. La prima volta macOS la blocca, perché non è autenticata ("notarizzata") da Apple:
   - **macOS 15 o successivo**: chiudi l'avviso, vai in **Impostazioni di Sistema > Privacy e sicurezza**, scorri fino a Sicurezza e premi **Apri comunque**.
   - **macOS 14**: fai clic destro sull'app, scegli **Apri** e conferma.
3. Dalla volta successiva si apre normalmente.

Lo sfondo della finestra è disegnato da `scripts/dmg-background.swift`. Durante la creazione si apre per qualche secondo una finestra del Finder e, la prima volta, macOS può chiedere il permesso di controllarlo.

Il DMG contiene solo l'app, mai i tuoi dati: sull'altro Mac si parte da zero.

Per lavorare sul codice si può anche aprire `Package.swift` con Xcode.

## Dove sono i dati

- Dati: `~/Library/Application Support/GestionaleSpese/dati.json`
- Backup: `~/Library/Application Support/GestionaleSpese/Backup/` (o la cartella scelta nell'app)

Sono semplici file JSON leggibili. Se il file dati dovesse risultare danneggiato, l'app lo mette da parte e recupera automaticamente l'ultimo backup.
