# Survive the Island

Versione digitale in italiano di **Survive the Island** (Julian Courtland-Smith, edizione Zygomatic 2024; illustrazioni di
Mr. Cuddington), realizzata in Godot 4 per la ludoteca di [tannoiser2.github.io](https://tannoiser2.github.io).

## Che cosa c'è

- Regole complete del gioco base, del **Monster Pack** (Kraken, Pterodattili, Balene, tessere Piranha e Uova) e dei **BFF**.
- Da 2 a 5 posti: ognuno Umano (su questo schermo o dal telefono), computer (Mozzo, Navigatore, Capitano) o vuoto; anche partite con soli computer.
- Tabellone originale in 2D e in 3D: tessere in rilievo (spiagge, foreste, montagne), esploratori animati fatti con Meshy
  (corrono, nuotano, festeggiano in salvo), zattere, creature del modulo TTS, uova, panorama dell'isola.
- Telefoni con QR code e TV come tavolo; la stessa stanza vale per giocare online a distanza (Firebase, radice `survive`).
- Regolamento illustrato completo (19 pagine, senza barre di scorrimento), tutorial a turni guidati.
- Salvataggio automatico (nel browser e su Firebase), replay finale continuo, LOG della partita da scaricare per allenare l'IA.

## Struttura

- `scripts/dati.gd` tabellone, tessere e creature; `scripts/motore.gd` regole (macchina a eventi, stato in JSON); `scripts/ia.gd` computer.
- `scripts/main.gd` interfaccia, menu dei posti, telefoni e ospiti; `scripts/tavola2d.gd` e `scripts/mondo3d.gd` le due viste.
- `scripts/regolamento.gd`, `scripts/tutorial.gd`, `scripts/tema.gd` (font Luckiest Guy, Permanent Marker, Patrick Hand).
- `web/` pagina del gioco, telefono (`telefono.html`, `js/telefono.js`) e collegamento con Firebase (`js/ponte.js`, `js/rete.js`).
- `tools/prepara_grafica.py` ricava tabellone, tessere, aiuti (quello base tradotto) e copertina dal modulo TTS;
  `tools/immagini_regolamento.py` le illustrazioni del regolamento; `tools/controlla_glifi.py` controlla i caratteri dei font.
- `tests/sim.gd` partite automatiche fra computer, `tests/compila.gd`, `tests/foto.gd` schermate.

## Pubblicazione

`tools/costruisci_web.sh` esporta in `build/web`. Il workflow `pages.yml` pubblica su GitHub Pages a mano o con un commit
che contiene `[pubblica]`; la ludoteca raccoglie la scheda da `ludoteca/` e porta il gioco anche sulla versione privata.

### Modelli naturali del 3D (gratuiti, CC0)
- Palme e cespugli: Quaternius, *Ultimate Stylized Nature*
- Montagne e rocce: Kay Lousberg, *KayKit Medieval Hexagon Pack*
