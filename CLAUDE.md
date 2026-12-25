# Dig Game — notes for Claude

## Jezik
- Sa mnom komuniciraj na srpskom (latinica). Tekst u igri, imena u kodu i commit poruke su na engleskom.

## Igra u jednoj rečenici
Kopaj dole, pronađi skriveno gnezdo, reši zagonetku čuvara, iznesi jaje, izlegni ljubimca koji ti zarađuje.

**Glavna ideja: „Outsmart the guardian“.** Svaka nova stvar (čuvar, alat, mod, kozmetika) treba da je pojača. Plan je u `docs/ROADMAP.md`.

## Projekat
- Roblox igra: Luau `--!strict`, Rojo 7.8 (`default.project.json`), ProfileStore (vendorovan u `src/server/Packages`).
- `src/shared/Config.luau` — SVE brojke: slojevi, lopate, retkosti, ljubimci, jaja, gnezda, ciljevi.
- `src/shared/Grid.luau` — ćelija (ix, iy, iz) ↔ svet. iy = 0 je gornji sloj, raste nadole. Blok = 4 stada. Slojevi: trava, zemlja (1–9), glina (10–19), kristal (20–29, traži Iron Shovel), bedrock (30).
- `src/shared/NestShape.luau` (veličina komore po vrsti: rezervisane ćelije, ko je unutra, zvona, ćelije bez lestava) i `LadderPlan.luau` (jedan tap = do 3 lestve uvis; isto pravilo na serveru i za ghost).
- `src/shared/DigMath.luau` (stepen pukotina, predikcija udarca, novčići po sloju) i `TokenBucket.luau` (tempo kopanja sa naletom) — isti kod na serveru i klijentu.
- `src/shared/Models.luau` — svi modeli od delova (jaje, ljubimci, jazavac, krtica…); server gradi svet, klijent jaje i ljubimca za otvaranje.
- `src/server/Services/` — Data (snimanje), Goals (traka cilja + poruke), Plots (placevi, inkubatori), Dig (polje blokova, lestve, reset na 15 min), Nests (jaje, snop svetla, prompt, ko nosi koje jaje; čuvarima daje `NestKit` pomoćnike), Eggs (nošenje, inkubator, otvaranje), Pets (prihod/s), Shop (lopate, alati), Settings (dugme za zvuk: `muted` u snimku, atribut `Muted`).
- `src/client/` — Digger (drži klik = kopaj, lestve; dodir preko TouchGesture; efekat udarca odmah, pre servera), DigFx (pukotine, kockice, podrhtavanje, „+N“; sve iz Pool-a, veličine iz FxBudget: pola na telefonu, tuđe samo u blizini), Sfx (zvuci po imenu iz `Config.SOUNDS`; prazan ID = tišina; `cut` = stari glas se brzo utiša kad krene novi; `loop` = petlja; pravila u SfxRules), SoundTest (`/soundtest` na ekranu; petlje 2 s, muzika 5 s), WorldSounds (jaje, kupovina, krtica, jazavac: hrkanje i buđenje iz atributa „Badger“ preko BadgerCue; Echo iz atributa „Echo“ preko EchoCue, zvona iz „Rung“), ChasePressure (dok te čuvar juri, atributi „Chased“ i „ChasedBy“: krila/šape sve glasnije i mek sjaj po ivicama ekrana što je bliže, bez treperenja; pravila u ChasePressureRules, brojke u `Config.PRESSURE`. Tu je i muzika jurnjave: krene za 0,3 s, posle jurnjave se utiša za 1,5 s, na 2 s na trećinu kad jazavac upadne u rupu, tiša što je čuvar bliže da šape budu iznad nje; pravila u ChaseMusicRules, brojke u `Config.CHASE_MUSIC`), CrystalGlow (krhotine i svetlo na najbližim `Glow` blokovima, pola na telefonu; izbor u GlowPick), DepthMood (ljubičasto svetlo i iskrice u kristalnom sloju; prelaz u DepthMoodRules), Hud (cilj, novčići, Home, poruke; raspored u Layout), PlayerList (naša lista igrača), Guide (strelica do cilja; meta u GuideTarget), Reveal (3D otvaranje jajeta u ViewportFrame-u, 5 nivoa iz `Config.REVEAL`, vreme i tap u RevealPlan).
- `src/server/Guard/` — čuvari gnezda, svaki u svom fajlu (`build`, opciono `canTake`):
  - Badger (jazavac = „zamrzni se“, a nosioca jajeta juri kroz tunele dok ga ne dodirne ili odustane);
  - MoleGate (krtica = ponovi redosled svetala);
  - Echo (slepi kristalni zmaj: zvono ga odvuče, jaje se uzima samo dok je kod zvona, leti za lopovom, nikad iznad kristalnog sloja; ko priđe jajetu: okret, uši, zvona svetle, 2 s „Echo hears you!“, pa blago guranje samo vodoravno do ivice komore (`kit.nudge`) i 3 s mira; pravila u EchoRules).
  - Kretanje: CellPath (BFS po ćelijama: hoda, pada, penje se 1 blok, nikad uz lestve; `fly` kroz vazduh u 6 pravaca), Walker (pomera samo usidreni PrimaryPart modela; hoda ili leti), ChaseRules (brzina, dodir, odustajanje, odmor posle jurnjave). Klijent glatko prati čuvare u `GuardView` (tag „Guard“, atribut „Hover“ = lebdi).
- `src/server/Services/Dev.luau` — dev komande u chatu: `/resetme` (početak), `/coins 10000`, `/shovel 3`, `/crystal` (u Echo komoru), `/badger` (u najbliže jazavčevo gnezdo), `/pets crystal` (svih 5 ljubimaca), `/egg rare` (najbliže jazavčevo gnezdo dobija common/rare/epic jaje), `/soundtest` (pušta sve zvuke redom: ime, ID, učitan ili ne; petlje 2 s, muzika 5 s; na kraju lista neučitanih). Rade u Studiju i za vlasnika igre (`game.CreatorId`).
- **Proba „jurnjava do kuće“** (`Config.CHASE_HOME.on`; samo jazavac i travnata jaja, `on = false` = staro ponašanje): krađa → „MY EGG! ❗“ → jazavac juri do granice placa (placevi su bezbedni). `Guard/HomeChase` (jurnjava, stanja u atributu „Badger“, nivo u atributu „Level“), `Guard/HomeChaseRules` (nivo, brzine, zalet, dodir, šta posle rupe/promašaja, gde izroni; isto u simulaciji), `Guard/SurfaceMap` (polje + zemlja oko njega, placevi čvrsti). Nivoi (`CHASE_HOME.levels`): easy = prva 2 jajeta (najviše 1 zalet, dodir = samo spoticanje), pa po retkosti jajeta 🦡 common (1 zalet, dodir = jaje nazad; 1 trik = kući), 🦡🦡 rare i 🦡🦡🦡 epic (2 zaleta, posle rupe/promašaja se ukopa i izroni iza; 2 trika = kući; epic brži). Trik = rupa (troši jedan zalet) ili sklanjanje sa crvene trake (0,8 s upozorenja, traka široka 2 × `reach`). 2 izgubljena jajeta zaredom = sledeća jurnjava nivo lakša. Rupa: pod iskopan u jurnjavi je zamka (`DigMath.rushHit` = trava/zemlja odmah), dugme TRAP (`client/TrapButton`, `shared/TrapRules`, taster F). Lestve: jazavac se ukopa, humka kreće već na vrhu lestava, izroni ≥ `popBehind` iza. Smešni delovi na klijentu: `BadgerFx` + `BadgerFxRules` (poza preko `GuardView.setPose`; vremena po nivou). WOW trenuci: `client/ChaseWow` + `ChaseWowRules` (krađa: zemlja se trese; rupa: prozorčić sa padom izbliza + pištaljka; kuća: jaje skoči u inkubator, konfete). Saveti samo prvi put (atribut „Tip“, `tips` u snimku): TRAP pulsira „TAP! 🕳️“, prvi zalet „DODGE! ↔️“. `tests/home_chase.spec` simulira svaki nivo × 0/1/2 trika × svako gnezdo × svaki plac.
- `tests/` — testovi čiste logike u Luau CLI-ju, bez Roblox-a (`*.spec.luau` + `lib.luau`; prva linija spec-a `-- source: <modul>`, dodatni moduli `-- with: <modul>` + `loadWith`). `balance.spec` je model vremena (prvo jaje, lopate, prvo Cave/Crystal jaje) na pravom Config-u: ispisuje tabelu i pada kad promena balansa pomeri korak > 20 % od cilja.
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

**Test lenjog igrača** (trajno pravilo, za svakog čuvara): igrač koji samo trči kući i ne koristi trik mora da izgubi jaje u većini kombinacija (gnezdo × plac), osim na prva dva jajeta. Svaki trik koji čuvar traži mora da se isplati. Proverava se simulacijom po težini sa 0, 1 i 2 trika (pravila važe u bar 80 % slučajeva), kao `tests/home_chase.spec` za jazavca.
- Dug: Echo i krtica još nemaju ovaj test (zapisano, uraditi kad dođu na red).

Uz to:
- Deci uvek mora biti jasno ŠTA da rade (traka cilja + svetleći stub iznad gnezda). KAKO da prođu čuvara otkrivaju sami.
- Svako gnezdo je mala zagonetka (strpljenje, pamćenje, prostor) — ne refleksi ni grind.
- Fer prema deci: nema smrti ni trajnog gubitka (uhvaćen = jaje se vraća u gnezdo), nema reklama, nema pritiska da plate.
- Prodaja: **„Uvek znaš šta kupuješ.“** Prodaje se samo udobnost i kozmetika.
  - Ne prodajemo sreću, jaja, slučajne nagrade ni novčiće.
  - Sreća se dobija samo igranjem.
  - Bez odbrojavanja koje pritiska i bez iskačućih ponuda.
- Tekst u igri: kratak engleski za decu koja jedva čitaju, sa emodžijima.
