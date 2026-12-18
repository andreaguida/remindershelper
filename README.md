<p align="center">
  <img src="Resources/AppIcon-1024.png" width="160" alt="Reminders Helper icon">
</p>

<h1 align="center">Reminders Helper</h1>

<p align="center">
  A Quick Entry panel for the macOS Reminders app, with Autofill from the app you're using.<br>
  <a href="#english">English</a> · <a href="#italiano">Italiano</a>
</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇︎ Download the latest version</b></a>
</p>

<p align="center">
  <img src="docs/screenshots/panel-en-light.png" width="600" alt="Reminders Helper Quick Entry panel">
</p>

> **Reminders Helper is an independent project. It is not affiliated with, sponsored or endorsed by Apple Inc.**
> Apple, macOS, Reminders, Safari, Mail and Finder are trademarks of Apple Inc., registered in the U.S. and other countries.
> The names are used only to describe which apps Reminders Helper works with.
>
> Reminders Helper is also not affiliated with, sponsored or endorsed by Cultured Code GmbH & Co. KG. Things is a trademark of Cultured Code. Reminders Helper contains no code, icons or other assets from Things; the idea of a quick-entry window is common to many task managers.

---

## English

Reminders Helper lives in the menu bar. Press a keyboard shortcut from any app and a small panel appears: type the reminder, pick when, the list and the priority, press Return and it's saved in your reminders, synced with iCloud like any other.

With **Autofill**, the panel is already filled in with what you're looking at: the page open in your browser, the email selected in Mail, the file selected in Finder or the open document. The link goes into the reminder's URL field, so you can open it again with one click.

### Features

- Global shortcuts, both customizable: **⌃⌥R** opens an empty panel, **⌃⌥⇧R** opens it with Autofill
- Autofill from Safari, Chrome, Arc, Brave, Edge, Vivaldi, Opera, Mail, Finder, TextEdit, Preview, Pages, Numbers, Keynote, BBEdit, Xcode and Microsoft Office
- Natural language in the title, in English or Italian: type *Dentist next Wednesday at 10am* and the reminder is "Dentist", due next Wednesday at 10. It understands *in three Fridays*, *the Thursday before Christmas*, *the first Monday of March*, *the last Friday of the month*, *3 days before Easter*, holidays, and repeats like *every Tuesday and Thursday at 7pm* or *every 2 weeks*. A click on the ✕ keeps the words in the title
- Quick choices for Today, Tonight, Tomorrow, This Weekend and Next Week, plus a calendar with time
- List picker with the list colors, priority, notes
- Default list of your choice: the Reminders default, a fixed list, or the last one you used (for 15 minutes, then back to the Reminders default)
- Keyboard-first: ↩ adds, ⌘S when, ⌘T today, ⌘L list, esc closes
- English and Italian, following your macOS language, with a manual choice in Settings
- Light and dark mode, automatic or fixed
- Menu bar icon optional (hidden by default, to save memory)
- No account, no tracking, no network connections

### Install with Homebrew

```bash
brew install --cask andreaguida/tap/reminders-helper
```

Then open Reminders Helper once from Applications to turn on the shortcuts. Homebrew removes the quarantine flag, so the app opens without the Gatekeeper warning, and `brew upgrade` keeps it up to date. To replace a copy you installed from the DMG, add `--force`.

### Download and install

1. Download the DMG from the [Releases](../../releases/latest) page.
2. Open it and drag **Reminders Helper** onto **Applications**.
3. Open Reminders Helper from Applications and allow access to your reminders.

**First launch.** The app isn't signed with an Apple Developer certificate, so macOS blocks it the first time saying it can't verify the developer. To open it:

1. Click **Done** in the warning.
2. Open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to the Reminders Helper message.
3. Confirm with **Open Anyway** and enter your Mac password or use Touch ID.

You only need to do this once. Alternatively, run this in Terminal after copying the app to Applications:

```bash
xattr -dr com.apple.quarantine "/Applications/Reminders Helper.app"
```

The first time you use Autofill with an app, macOS asks whether Reminders Helper may control it: click **Allow**.

### Light on memory

Like the helpers of other task managers, Reminders Helper is split in two. **Reminders Helper Agent** is a small background process that owns the shortcuts and the menu bar icon and starts at login. The app with the panel and Settings opens only when you press a shortcut and quits by itself 20 seconds after you close it, so it takes no memory while you're not using it.

The menu bar icon needs AppKit, which costs about 60 MB of real memory in any app, even an empty one. That's why the icon is hidden by default: the agent runs as a light version written in C without AppKit, about 20 MB of real memory and 7 MB of its own. Turn the icon on in Settings if you want it; the agent switches in place.

### Hidden menu bar icon

If you hide the icon in Settings, open Reminders Helper again from Applications or Spotlight to get back to Settings. The shortcuts keep working.

### Requirements

- macOS 14 Sonoma or later, Apple Silicon or Intel

### How the URL field works

macOS has no public API to set the URL field of a reminder (EventKit only stores a link that the Reminders app doesn't show). Reminders Helper creates the reminder with EventKit, then sets the URL with the system ReminderKit framework, loaded at runtime from macOS itself. No Apple code is included in this repository. If a future macOS version changes that framework, the link is saved in the reminder's notes instead.

### Privacy

Everything stays on your Mac. The app reads the frontmost page, email or file only when you press the Autofill shortcut, and only to fill in the panel. It makes no network connections.

### Build from source

You need Xcode or the Command Line Tools (`xcode-select --install`). Then run:

```bash
bash build.sh            # builds a universal app in build/
bash build.sh --install  # also copies it to Applications and opens it
```

`scripts/make-dmg.sh` creates the DMG. The GitHub Actions workflow in `.github/workflows` builds the app on every push, publishes a release for every `v*` tag and can sign and notarize it if you add an Apple Developer certificate as repository secrets (see `scripts/sign-and-notarize.sh`).

### Uninstall

Quit Reminders Helper from its menu bar icon and move it to the Trash. Settings are in `~/Library/Preferences/it.andreaguida.remindershelper.plist`.

---

## Italiano

Reminders Helper vive nella barra dei menu. Premi una scorciatoia da qualsiasi app e compare un piccolo pannello: scrivi il promemoria, scegli quando, la lista e la priorità, premi Invio e lo trovi nei tuoi promemoria, sincronizzato con iCloud come tutti gli altri.

Con l'**Autofill** il pannello è già compilato con quello che stai guardando: la pagina aperta nel browser, l'email selezionata in Mail, il file selezionato nel Finder o il documento aperto. Il link finisce nel campo URL del promemoria, così lo riapri con un clic.

### Funzioni

- Scorciatoie globali personalizzabili: **⌃⌥R** apre il pannello vuoto, **⌃⌥⇧R** lo apre con l'Autofill
- Autofill da Safari, Chrome, Arc, Brave, Edge, Vivaldi, Opera, Mail, Finder, TextEdit, Anteprima, Pages, Numbers, Keynote, BBEdit, Xcode e Microsoft Office
- Linguaggio naturale nel titolo, in italiano o in inglese: scrivi *Dentista mercoledì prossimo alle 10* e il promemoria diventa "Dentista", con scadenza mercoledì alle 10. Capisce *tra tre venerdì*, *il giovedì prima di Natale*, *il primo lunedì di marzo*, *l'ultimo venerdì del mese*, *3 giorni prima di Pasqua*, le festività e le ripetizioni come *ogni martedì e giovedì alle 19* o *ogni 2 settimane*. Un clic sulla ✕ lascia le parole nel titolo
- Scelte rapide Oggi, Stasera, Domani, Questo weekend e Settimana prossima, più un calendario con l'orario
- Scelta della lista con i suoi colori, priorità, note
- Lista predefinita a tua scelta: quella di Promemoria, una lista fissa o l'ultima usata (per 15 minuti, poi torna quella di Promemoria)
- Tutto da tastiera: ↩ aggiunge, ⌘S data, ⌘T oggi, ⌘L lista, esc chiude
- In italiano e in inglese, secondo la lingua di macOS, con scelta manuale nelle Impostazioni
- Modalità chiara e scura, automatica o fissa
- Icona nella barra dei menu facoltativa (nascosta di default, per risparmiare memoria)
- Nessun account, nessun tracciamento, nessuna connessione di rete

### Installarla con Homebrew

```bash
brew install --cask andreaguida/tap/reminders-helper
```

Poi apri Reminders Helper una volta da Applicazioni per attivare le scorciatoie. Homebrew toglie l'attributo di quarantena, quindi l'app si apre senza l'avviso di Gatekeeper, e `brew upgrade` la tiene aggiornata. Per sostituire una copia installata dal DMG, aggiungi `--force`.

### Scaricarla e installarla

1. Scarica il DMG dalla pagina [Releases](../../releases/latest).
2. Aprilo e trascina **Reminders Helper** nella cartella **Applicazioni**.
3. Apri Reminders Helper da Applicazioni e consenti l'accesso ai promemoria.

**Prima apertura.** L'app non è firmata con un certificato Apple Developer, quindi la prima volta macOS la blocca dicendo che non può verificare lo sviluppatore. Per aprirla:

1. Fai clic su **Fine** nell'avviso.
2. Apri **Impostazioni di Sistema → Privacy e sicurezza**, scorri in basso e fai clic su **Apri comunque** accanto al messaggio su Reminders Helper.
3. Conferma con **Apri comunque** e inserisci la password del Mac o usa Touch ID.

Basta farlo una volta sola. In alternativa, dopo aver copiato l'app in Applicazioni, lancia questo comando nel Terminale:

```bash
xattr -dr com.apple.quarantine "/Applications/Reminders Helper.app"
```

La prima volta che usi l'Autofill con un'app, macOS chiede se Reminders Helper può controllarla: fai clic su **Consenti**.

### Leggera sulla memoria

Come gli helper di altri task manager, Reminders Helper è divisa in due. **Reminders Helper Agent** è un piccolo processo in background che gestisce le scorciatoie e l'icona nella barra dei menu e parte all'avvio del Mac. L'app con il pannello e le Impostazioni si apre solo quando premi una scorciatoia e si chiude da sola 20 secondi dopo che l'hai chiusa, così non occupa memoria mentre non la usi.

L'icona nella barra dei menu richiede AppKit, che in qualsiasi app costa circa 60 MB di memoria reale, anche in una vuota. Per questo l'icona è nascosta di default: l'helper gira in una versione leggera scritta in C senza AppKit, circa 20 MB di memoria reale e 7 MB propri. Se la vuoi, attivala nelle Impostazioni: l'helper cambia versione al volo.

### Icona nascosta

Se nascondi l'icona dalle Impostazioni, per tornarci apri di nuovo Reminders Helper da Applicazioni o da Spotlight. Le scorciatoie continuano a funzionare.

### Requisiti

- macOS 14 Sonoma o successivo, Apple Silicon o Intel

### Come funziona il campo URL

macOS non offre un'API pubblica per impostare il campo URL di un promemoria (EventKit salva solo un link che l'app Promemoria non mostra). Reminders Helper crea il promemoria con EventKit e poi imposta l'URL con il framework di sistema ReminderKit, caricato al momento da macOS stesso. In questo repository non c'è codice di Apple. Se una versione futura di macOS cambiasse quel framework, il link viene salvato nelle note del promemoria.

### Privacy

Tutto resta sul tuo Mac. L'app legge la pagina, l'email o il file in primo piano solo quando premi la scorciatoia dell'Autofill, e solo per compilare il pannello. Non fa connessioni di rete.

### Compilarla dai sorgenti

Servono Xcode oppure i Command Line Tools (`xcode-select --install`). Poi lancia:

```bash
bash build.sh            # compila un'app universale in build/
bash build.sh --install  # la copia anche in Applicazioni e la apre
```

`scripts/make-dmg.sh` crea il DMG. Il workflow di GitHub Actions in `.github/workflows` compila l'app a ogni push, pubblica una release per ogni tag `v*` e può firmarla e notarizzarla se aggiungi un certificato Apple Developer tra i segreti del repository (vedi `scripts/sign-and-notarize.sh`).

### Disinstallarla

Esci da Reminders Helper dall'icona nella barra dei menu e spostala nel Cestino. Le impostazioni sono in `~/Library/Preferences/it.andreaguida.remindershelper.plist`.

> **Reminders Helper è un progetto indipendente, non affiliato, sponsorizzato né approvato da Apple Inc.**
> Apple, macOS, Promemoria, Safari, Mail e Finder sono marchi di Apple Inc., registrati negli Stati Uniti e in altri Paesi. I nomi sono usati solo per indicare con quali app funziona Reminders Helper.
>
> Reminders Helper non è nemmeno affiliata, sponsorizzata né approvata da Cultured Code GmbH & Co. KG. Things è un marchio di Cultured Code. Reminders Helper non contiene codice, icone o altre risorse di Things; l'idea di una finestra di inserimento rapido è comune a molti task manager.

---

## Screenshots · Schermate

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/panel-en-dark.png" alt="Quick Entry panel, dark mode"><br><sub>Dark mode · Modalità scura</sub></td>
    <td align="center"><img src="docs/screenshots/panel-it-light.png" alt="Quick Entry panel in Italian"><br><sub>Italian · Italiano</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/when-en-light.png" alt="When picker"><br><sub>When · Quando</sub></td>
    <td align="center"><img src="docs/screenshots/settings-en-light.png" alt="Settings"><br><sub>Settings · Impostazioni</sub></td>
  </tr>
</table>

---

## Credits · Crediti

- Built with [Claude](https://claude.ai) by Anthropic · Realizzata con [Claude](https://claude.ai) di Anthropic
- Made by · Realizzata da [Andrea Guida](https://andreaguida.me)
- License · Licenza: [MIT](LICENSE)
