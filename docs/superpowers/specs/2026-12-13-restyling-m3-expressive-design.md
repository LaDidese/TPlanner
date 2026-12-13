# Restyling dell'app in Material 3 Expressive — design

Data: 13 dicembre 2026. Stato: bozza, da approvare.
Mock di riferimento: variante **B** della tela https://claude.ai/artifact/S5V912ihuqE98Vvg31Lvx8
(righe "B · …": Oggi, Checklist, I miei viaggi, Itinerario, Giorno, Documenti, Modulo voce).

## Perché
Davide vuole che l'app segua le regole di Material Design 3. Fra tre bozze ha scelto la **B,
M3 Expressive**: titoli grandi e decisi, forme molto arrotondate, liste raggruppate in blocchi,
pulsanti uniti in gruppi, colore pieno per ciò che conta adesso. Da ora **tutto ciò che si crea o
si modifica segue Material 3** (regola in CLAUDE.md, Convenzioni).

## Obiettivi
- Tutte le schermate esistenti con l'aspetto della variante B, con le stesse funzioni di oggi.
- Le regole visive in **un solo posto**: il tema (`lib/app/theme.dart`) e pochi widget comuni in
  `lib/core/widgets/`; le schermate non ripetono colori, raggi o stili.
- `docs/design/linee-guida.md` riscritto per la variante B, così ogni nuova schermata parte giusta.

## Non obiettivi
- Nuove funzioni o cambi di comportamento (stessi flussi, stessi testi salvo i titoli duplicati).
- La schermata Spese (non esiste ancora: nascerà già in stile B).
- Animazioni "a molla" Expressive su misura: si usano quelle predefinite di Flutter.

## Anti-obiettivi (sarebbe un fallimento anche se "funziona")
- Colori esadecimali o raggi scritti a mano nelle schermate.
- Aree da toccare sotto i 48 px, testo sotto il contrasto 4,5:1, tema scuro rotto.
- Un widget Material ufficiale rifatto a mano quando quello di Flutter basta.

## Vincoli
- Flutter ha un supporto **parziale** a M3 Expressive: `StyleVariant.material3Expressive` esiste per
  pulsanti e pulsanti a icona (`material_ui` 1.12). Si attiva dove c'è; il resto (blocchi di lista,
  gruppi di pulsanti, barra in basso) si ottiene con il tema e con widget comuni nostri, costruiti
  sopra i componenti Material (`ListTile`, `Checkbox`, `FilledButton`, `NavigationBar`…), mai da zero.
- Font **Roboto Flex** incluso nell'app come file (licenza OFL), **senza pacchetti nuovi** (niente
  `google_fonts`, che scaricherebbe il font da internet: l'app deve funzionare offline).
  Peso stimato: circa 1,7 MB. *(scelta di Claude)*
- Colori solo dai ruoli del `ColorScheme` generato dal seme `#2E6B8A` (invariato).

## Approcci considerati (scelta di Davide: B)
| | Cosa | Perché sì / perché no |
|---|---|---|
| A. M3 di riferimento | Roboto, componenti standard, card con bordo | Il più sicuro, ma Davide lo trova meno curato |
| **B. M3 Expressive** | Roboto Flex, forme ampie, liste a blocchi, gruppi di pulsanti | **Scelto** |
| C. M3 a liste, font iPhone | Liste con divisori, font di sistema | Più "da iPhone", meno carattere |

## Il linguaggio visivo (dalla variante B)

### Tipografia (Roboto Flex, scala M3 con pesi più decisi)
| Elemento | Stile |
|---|---|
| Titolo grande della pagina ("Kyoto", "Checklist", "I miei viaggi") | 36/44, peso 700, sotto la barra |
| Nome del viaggio nella barra in alto | 16, peso 600, `onSurfaceVariant` |
| Intestazione di sezione ("Dopo", "Da fare oggi", "Preparazione viaggio") | 18/24, peso 700, `onSurface` |
| Titolo di una riga | 16, peso 600 |
| Testo secondario (luogo, date) | 14, `onSurfaceVariant` |
| Etichette di pulsanti e chip | 14–15, peso 600–700 |
| Orari e importi | cifre tabulari, come oggi |

### Forme
| Elemento | Raggio |
|---|---|
| Card grandi (radar, Adesso, viaggio in evidenza, tappa) | 28 |
| Blocchi di lista: primo e ultimo elemento | 20 sul lato esterno, 6 sul lato interno, 2 px tra un elemento e l'altro |
| Card del giorno (Itinerario) | 22 |
| Pulsanti, chip, campi di ricerca | a pillola (tutto tondo) |
| Gruppo di pulsanti uniti | 24 all'esterno, 8 all'interno |
| Campi dei moduli (pieni, senza bordo) | 16 |
| FAB esteso | 20, alto 64 |
| Riquadro data, orario in un riquadro | 12–14 |

### Colori (ruoli)
| Uso | Ruolo |
|---|---|
| Sfondo pagina | `surface` |
| Elementi dei blocchi di lista, card del giorno | `surfaceContainerLowest` |
| Card del radar, barra in basso, pulsante indietro | `surfaceContainer` |
| Campi dei moduli, segmenti non scelti | `surfaceContainerHigh` |
| **Adesso**, viaggio in evidenza, FAB, scheda attiva, segmento scelto | `primary` / `onPrimary` |
| Giorno di oggi (Itinerario), chip "ADESSO" e "Fra N giorni" | `primaryContainer` / `onPrimaryContainer` |
| Riquadro data e orario, pulsante del biglietto, contatore "3/8", tappa | `secondaryContainer` / `onSecondaryContainer` |
| Icona di viaggio e di documento | `tertiaryContainer` |
| In ritardo, Elimina | `error` (sempre con icona o testo) |

### Componenti comuni (in `lib/core/widgets/`, nomi lasciati al builder)
- **Blocco di lista**: raggruppa righe (`ListTile` o righe nostre) con i raggi 20/6 e 2 px di
  stacco. Si usa in Oggi, Checklist, I miei viaggi, Giorno, Documenti, tappe.
- **Gruppo di pulsanti uniti**: due o tre pulsanti affiancati ("Biglietto | Indicazioni") e,
  con uno selezionato, al posto del `SegmentedButton` (tipo di voce: Attività | Trasporto | Alloggio).
- **Titolo grande della pagina**: sotto la barra, scorre con il contenuto.
- **Barra in basso**: come nel mock, la scheda attiva è una pillola `primary` con icona ed etichetta
  affiancate; le altre icona più etichetta piccola. Se `NavigationBar` non lo permette con il
  tema, un widget nostro con la stessa semantica (schede, scheda selezionata per VoiceOver).
- Spunte: **`Checkbox` quadrata di Material** al posto dei cerchi disegnati a mano.
- Pulsante indietro: tondo, sfondo `surfaceContainer`.

## Titoli e barra in alto *(scelte di Claude dopo il controllo del builder)*
- **Titolo grande** solo sulle pagine principali: I miei viaggi, Oggi, Checklist, Altro, Documenti.
  Itinerario, dettaglio del giorno, tappe, mappa, visualizzatore e moduli tengono la barra normale,
  come nel mock.
- Dentro un viaggio la barra in alto mostra sempre il **nome del viaggio** (piccolo, `onSurfaceVariant`).
- **Oggi**: il titolo grande è la tappa del giorno; prima del viaggio la prima tappa, dopo l'ultima
  (stessa regola del radar). Viaggio senza tappe: il nome del viaggio, e solo in quel caso la barra
  non lo ripete.

## Le schermate
Tutte come nella riga B della tela. Note per ciascuna:
- **I miei viaggi**: titolo grande; il primo viaggio in arrivo è una card `primary` raggio 28 con
  chip "Fra N giorni"; gli altri in un blocco di lista con icona in un quadrato `tertiaryContainer`;
  "Passati" con quadrato grigio. FAB "Nuovo viaggio".
- **Moduli** (viaggio, voce, tappa, voce della checklist, documento): X a sinistra, titolo, "Salva"
  a destra; campi pieni raggio 16 con etichetta sopra; scelte a gruppo di pulsanti uniti; "Salva"
  pieno a tutta larghezza alto 48; "Elimina" testuale in `error`.
- **Itinerario**: "Vai a oggi" tonale a pillola; intestazione della tappa come oggi; card del giorno
  raggio 22 su `surfaceContainerLowest`, oggi su `primaryContainer` con riquadro data `primary`.
- **Dettaglio del giorno**: card della tappa raggio 28; voci in un blocco di lista con orario,
  icona del tipo, titolo, luogo e pulsante tonale del biglietto; "Da fare in giornata".
- **Elenco delle tappe e mappa del viaggio**: blocchi di lista e card raggio 28; la mappa resta
  com'è, cambiano solo pannelli e pulsanti.
- **Oggi**: titolo grande con la tappa (niente più titolo del viaggio ripetuto sotto la barra);
  radar in card `surfaceContainer` raggio 28 con mappa raggio 20, pulsante play quadrato-arrotondato
  56 px `primary`, barra di avanzamento spessa 8; Adesso su `primary` con gruppo
  "Biglietto | Indicazioni"; Dopo, Da fare oggi e Preparazione viaggio in blocchi di lista.
- **Checklist**: titolo grande "Checklist"; ogni sezione con intestazione 18/700 e contatore in un
  chip `secondaryContainer`; voci in un blocco con `Checkbox`; "Aggiungi voce" come ultima riga del
  blocco; "Completate (N)" come chip tonale.
- **Altro e Documenti**: titolo grande; documenti in un blocco con icona `tertiaryContainer`;
  visualizzatore: solo barra e pulsanti.
- **Barra "completata" con Annulla/Allega, finestre di conferma, fogli dal basso**: forme del tema
  (raggio 28), nessun cambio di comportamento.

## Tema scuro
Stessi ruoli, con un'eccezione *(scelta di Claude)*: in scuro `surfaceContainerLowest` è più scuro
dello sfondo e i blocchi non si staccherebbero, quindi i blocchi di lista e le card del giorno usano
`surfaceContainerLowest` in chiaro e `surfaceContainer` in scuro. La scelta sta nel widget comune,
non nelle schermate. Ogni schermata si controlla anche in scuro (contrasto).

## Come si procede
A piccoli passi, come da CLAUDE.md: dopo ogni passo riassunto, prova sul simulatore e conferma di
Davide. Primo passo: tema, font e widget comuni (l'app cambia già aspetto in molti punti); poi un
passo per gruppo di schermate (viaggi; itinerario; Oggi; Checklist; Altro e documenti).

## Lasciato al builder
- La divisione dei widget comuni e i loro nomi.
- Se attivare `StyleVariant.material3Expressive` su pulsanti e icone o ottenere lo stesso aspetto con
  il tema, purché il risultato corrisponda al mock.
- L'ordine dei passi, purché ogni passo lasci l'app intera e coerente.

## Test da prevedere
- I test esistenti restano verdi: provano il comportamento, non l'aspetto. Si aggiornano solo i
  punti che cercano elementi cambiati (es. i cerchi della spunta diventati `Checkbox`).
- Test dei widget comuni: blocco di lista (raggi del primo, intermedio, ultimo), gruppo di pulsanti
  (selezione, semantica), barra in basso (scheda selezionata per VoiceOver).
- Una prova per schermata a 320 px di larghezza con testo grande (1,5×): niente overflow.
- Verifica sul simulatore in chiaro e in scuro, schermata per schermata.
