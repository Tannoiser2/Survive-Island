# Analisi delle partite dei migliori giocatori di Board Game Arena

28 partite vinte da 7 giocatori fra i primi della classifica Elo di Survive The Island su BGA (valemolinawh,
TheThrushKnocks, mandaka, 95papaours, jsilva1996, PakDKarwo, Prangthiti), lette dal punto di vista del vincitore
(15 partite a 2 giocatori, 8 a 3, 5 a 4).

| Misura | Migliori di BGA | Nostra IA prima | Nostra IA dopo |
|---|---|---|---|
| Vincitore a 2 giocatori: salvati / punti | 11-15 / 33-54 | 3-4 / 12-17 | 9-12 / 30-53 |
| Salvataggi con zattera / a nuoto | 256 / 21 | 28 / 10 | 46 / 4 |
| Eliminati nel proprio turno: propri / altrui | 16 / 149 | 27 / 55 | 3 / 67 |
| Tessere tolte sotto i propri esploratori | 1 su 433 | 7 su 150 | 2 su 112 |
| Turni chiusi senza usare tutti i movimenti | quasi mai | 71 su 74 | 0 |

Schieramento dei vincitori (valore: distanza media dalla salvezza, ordine medio di posa, quota sulla costa):
5: 4,7 / 2,3° / 100% — 4: 4,9 / 6° / 100% — 3: 5,4 / 9,7° / 67% — 2: 6,2 / 13,3° / 42% — 1: 6,7 / 17° / 77%.

Mediana dei salvataggi: alla 20ª tessera tolta (primo quartile 14ª, ultimo 27ª).

Correzioni fatte all'IA: premio per la vicinanza alla salvezza di ogni esploratore (una remata avvicina tutti
quelli a bordo), crescente avvicinandosi (si finisce una zattera alla volta), mai negativo (un esploratore vivo vale
sempre più di uno perso); si usano tutti i movimenti a meno che ogni mossa peggiori la situazione.

## Partite a 3 e 4 giocatori

| Misura | Migliori di BGA | Nostra IA prima | Nostra IA dopo |
|---|---|---|---|
| Vincitore a 3: punti (media) | 18-26 (23) | 15-24 (19) | 19-27 (23) |
| Vincitore a 4: punti (media) | 19-24 (22) | 9-21 (16) | 17-21 (19) |
| Esploratori salvati per partita a 3 / a 4 | 16 / 17 | 13 / 11 | 14 / 13 |

A 3 giocatori tutti i salvataggi in zattera dei vincitori (44 su 44) avvengono su zattere condivise con esploratori
avversari: con il pareggio si controlla la zattera, e chiunque remi porta in salvo anche gli altri.
Correzioni: in più giocatori l'IA pensa soprattutto ai propri tesori (colpire gli altri aiuta i terzi) e considera
le zattere condivise un passaggio verso la salvezza.
