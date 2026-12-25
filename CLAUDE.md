# Dig Game — notes for Claude

## Jezik
- Sa mnom komuniciraj na srpskom (latinica). Tekst u igri, imena u kodu i commit poruke su na engleskom.

## Igra u jednoj rečenici
Kopaj dole, pronađi skriveno gnezdo, reši zagonetku čuvara, iznesi jaje, izlegni ljubimca koji ti zarađuje.

## Projekat
- Roblox igra: Luau `--!strict`, Rojo 7.8 (`default.project.json`), ProfileStore (vendorovan u `src/server/Packages`).
- `src/shared/Config.luau` — SVE brojke: slojevi, lopate, retkosti, ljubimci, jaja, gnezda, ciljevi.
- `src/shared/Grid.luau` — ćelija (ix, iy, iz) ↔ svet. iy = 0 je gornji sloj, raste nadole. Blok = 4 stada.
- `src/shared/DigMath.luau` (stepen pukotina, predikcija udarca, novčići po sloju) i `TokenBucket.luau` (tempo kopanja sa naletom) — isti kod na serveru i klijentu.
- `src/shared/Models.luau` — svi modeli od delova (jaje, ljubimci, jazavac, krtica…); server gradi svet, klijent jaje i ljubimca za otvaranje.
- `src/server/Services/` — Data (snimanje), Goals (traka cilja + poruke), Plots (placevi, inkubatori), Dig (polje blokova, lestve, reset na 15 min), Nests (jazavac = „zamrzni se“, a nosioca jajeta juri kroz tunele dok ga ne dodirne ili odustane; krtica = ponovi redosled svetala), Eggs (nošenje, inkubator, otvaranje), Pets (prihod/s), Shop (lopate, alati), Settings (dugme za zvuk: `muted` u snimku, atribut `Muted`).
- `src/client/` — Digger (drži klik = kopaj, lestve; dodir preko TouchGesture; efekat udarca odmah, pre servera), DigFx (pukotine, kockice, podrhtavanje, „+N“; sve iz Pool-a, veličine iz FxBudget: pola na telefonu, tuđe samo u blizini), Sfx (zvuci po imenu iz `Config.SOUNDS`; prazan ID = tišina; pravila u SfxRules), WorldSounds (jaje, kupovina, krtica, jazavac: hrkanje i buđenje iz atributa „Badger“ preko BadgerCue), Hud (cilj, novčići, Home, poruke; raspored u Layout), PlayerList (naša lista igrača), Guide (strelica do cilja; meta u GuideTarget), Reveal (3D otvaranje jajeta u ViewportFrame-u, 5 nivoa iz `Config.REVEAL`, vreme i tap u RevealPlan).
- `src/server/Guard/` — kretanje čuvara gnezda (sada jazavac, posle i drugi): CellPath (BFS po ćelijama: hoda, pada, penje se 1 blok, nikad uz lestve), Walker (pomera samo usidreni PrimaryPart modela), ChaseRules (brzina, dodir, odustajanje). Klijent glatko prati čuvare u `GuardView` (tag „Guard“).
- `src/server/Services/Dev.luau` — dev komanda u chatu `/resetme` (vraća igrača na početak). Radi u Studiju i za vlasnika igre (`game.CreatorId`).
- `tests/` — testovi čiste logike u Luau CLI-ju, bez Roblox-a (`*.spec.luau` + `lib.luau`; prva linija spec-a `-- source: <modul>`, dodatni moduli `-- with: <modul>` + `loadWith`).
- Server je autoritativan: klijent šalje samo „kopaj ćeliju X“ / „lestve u ćeliju X“, server proverava domet i tempo.

## Provera pre commita
```
[ -f globalTypes.d.luau ] || curl -fsSL -o globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau
rojo sourcemap default.project.json -o sourcemap.json
luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --ignore="src/server/Packages/**" src
tests/run.sh
rojo build default.project.json -o dig-game.rbxl
```
Nula grešaka i `ALL TESTS PASSED`. Igru proveri u Studiju (Play).
- `tests/run.sh` koristi `luau` iz `rokit.toml` (`rokit install`). Testovi stubuju Roblox servise, pa pokrivaju logiku (ciljevi, dodir, raspored, strelica, reset), ali ne i ponašanje engine-a. To se i dalje proverava u Studiju.
- `globalTypes.d.luau` (Roblox tipovi) nije u repou (`.gitignore`); prva linija ga skine ako fali. Bez njega luau-lsp prijavi ~2000 lažnih grešaka („Unknown global 'task'“) a ipak izađe sa kodom 0 — uvek pogledaj izlaz, ne samo exit kod.

## Pravila dizajna
Pet pravila, ovim redom važnosti (kad se sukobe, važi ono ranije):
1. Jasno: dete uvek zna šta radi i zašto je uspelo ili nije.
2. Pregledno: jedna poruka i jedan cilj odjednom.
3. Ritam: mirno kopanje → napeta krađa → olakšanje → radost. Posle svake jurnjave sledi predah.
4. Iznenađenje: na svakih 1–2 min igranja nešto neočekivano i lepo. Dobija se samo igranjem, nikad plaćanjem.
5. Uzbudljivo, ne strašno: bez naglih plašenja, čuvari su smešni.

U svakom planu napiši kako nova stvar ispunjava ovih 5 pravila.

Uz to:
- Deci uvek mora biti jasno ŠTA da rade (traka cilja + svetleći stub iznad gnezda). KAKO da prođu čuvara otkrivaju sami.
- Svako gnezdo je mala zagonetka (strpljenje, pamćenje, prostor) — ne refleksi ni grind.
- Fer prema deci: nema smrti ni trajnog gubitka (uhvaćen = jaje se vraća u gnezdo), nema plaćene sreće, nema reklama, nema pritiska da plate. Prodaje se samo udobnost i kozmetika.
- Tekst u igri: kratak engleski za decu koja jedva čitaju, sa emodžijima.
