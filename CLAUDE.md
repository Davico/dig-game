# Dig Game — notes for Claude

## Jezik
- Sa mnom komuniciraj na srpskom (latinica). Tekst u igri, imena u kodu i commit poruke su na engleskom.

## Igra u jednoj rečenici
Kopaj dole, pronađi skriveno gnezdo, reši zagonetku čuvara, iznesi jaje, izlegni ljubimca koji ti zarađuje.

## Projekat
- Roblox igra: Luau `--!strict`, Rojo 7.8 (`default.project.json`), ProfileStore (vendorovan u `src/server/Packages`).
- `src/shared/Config.luau` — SVE brojke: slojevi, lopate, retkosti, ljubimci, jaja, gnezda, ciljevi.
- `src/shared/Grid.luau` — ćelija (ix, iy, iz) ↔ svet. iy = 0 je gornji sloj, raste nadole. Blok = 4 stada.
- `src/server/Services/` — Data (snimanje), Goals (traka cilja + poruke), Plots (placevi, inkubatori), Dig (polje blokova, lestve, reset na 15 min), Nests (jazavac = „zamrzni se“, krtica = ponovi redosled svetala), Eggs (nošenje, inkubator, otvaranje), Pets (prihod/s), Shop (lopate, alati).
- `src/client/` — Digger (drži klik = kopaj, lestve), Hud (cilj, novčići, poruke), Reveal (otvaranje jajeta).
- Server je autoritativan: klijent šalje samo „kopaj ćeliju X“ / „lestve u ćeliju X“, server proverava domet i tempo.

## Provera pre commita
```
[ -f globalTypes.d.luau ] || curl -fsSL -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --ignore="src/server/Packages/**" src
rojo build default.project.json -o dig-game.rbxl
```
Nula grešaka. Igru proveri u Studiju (Play).
- `globalTypes.d.luau` (Roblox tipovi) nije u repou (`.gitignore`); prva linija ga skine ako fali. Bez njega luau-lsp prijavi ~2000 lažnih grešaka („Unknown global 'task'“) a ipak izađe sa kodom 0 — uvek pogledaj izlaz, ne samo exit kod.

## Pravila dizajna
- Deci uvek mora biti jasno ŠTA da rade (traka cilja + svetleći stub iznad gnezda). KAKO da prođu čuvara otkrivaju sami.
- Svako gnezdo je mala zagonetka (strpljenje, pamćenje, prostor) — ne refleksi ni grind.
- Fer prema deci: nema smrti ni trajnog gubitka (uhvaćen = jaje se vraća u gnezdo), nema plaćene sreće, nema reklama, nema pritiska da plate. Prodaje se samo udobnost i kozmetika.
- Tekst u igri: kratak engleski za decu koja jedva čitaju, sa emodžijima.
