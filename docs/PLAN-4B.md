# Sesija 4B: hitna popravka zmaja, pa iznenađenja i kolekcija

> **Stanje (25.12.2026):** iz DELA 0 rade se samo commit B i C. Odloženo: commit A, commit D i DEO 1 (4B).

## Redosled rada
1. **Korak 0:** ceo ovaj plan ide u `docs/PLAN-4B.md`, zatim commit „Docs: plan for 4B, Echo fix first“. U plan modu ne mogu da pišem van fajla plana, pa je ovo prvi korak odmah posle odobrenja.
2. **DEO 0:** popravke zmaja → provere iz CLAUDE.md → zasebni commitovi → `git push origin main` → **STANEM**. Javim razmak iz sva tri scenarija i šta ručno proveravaš.
3. **DEO 1 (4B)** kreće tek kad napišeš „nastavi 4B“.
   - ⚠️ Odeljak „4B IZMENE“ nije stigao u poruci, jer je nalepljen samo „ZMAJ“. Pošalji ga uz „nastavi 4B“; dok ne stigne, DEO 1 ide po planu ispod.

---

# DEO 0: popravke zmaja (Echo)

## Zašto
Dete (9) kaže dve stvari:
- „Kad uzmem jaje, niko me ne juri.“ Uzrok: posle krađe Echo i dalje njuši do kraja (`sniff = 4` s), pa još `alert = 1.5` s. Lopov ima 4–5,5 s prednosti, a do izlaza iz kristala mu treba samo ~3 s (komora na iy 25–26, svega 5–6 redova).
- „Dole me neko tuče.“ Uzrok: guranje deli `Config.BADGER.push = 70` i baca igrača uvis (+45). Upozorenje traje samo 1,2 s, a Echo se ne okreće ka igraču, pa se ne vidi ko gura ni zašto.

## Commitovi (svaki sa proverama iz CLAUDE.md)

### Commit A: Echo odmah primeti krađu, brži je, a gnezda su dublja (stavke 1–4)
Ide u jedan commit jer se brojke iz 2–3 podešavaju simulacijom iz stavke 4, a testovi moraju biti zeleni u svakom commitu.
1. **Primećuje krađu** (`Echo.luau`, `EchoRules.luau`):
   - `sniff` i `flyTo` ka zvonu prekidaju se kad jaje **ove** komore nestane *tokom tog* njuškanja ili leta (pamti se `present` na početku). U jurnjavi drugo zvono i dalje traje punih `sniff` sekundi, jer je jaje već nestalo.
   - `Config.ECHO.notice = 0.5`: posle toliko sekundi stane, okrene se ka lopovu (`Walker.face`) i pređe u `alert`. Iznad glave i na natpisu komore piše „MY EGG! ❗“ (veliko, crveno) i čuje se glasniji `echo_alert`.
   - `alert = 0.5`, pa je ukupno 1 s od krađe do jurnjave. Ako se krađa desi dok leti ka zvonu, okreće se tu gde jeste, uz isto upozorenje.
   - `EchoRules.hearsBells("alert") = true`: zvono zazvonjeno u toj sekundi se ne gubi, nego posle `alert` odleti tamo. Treba za scenario C. Test i komentar se menjaju uz objašnjenje.
2. **Brži zmaj:** `speedStart = 10, speedGain = 1.5, speedMax = 15` (`firstEggSpeed` = 15, kao sada `speedMax`).
3. **Dublja gnezda:** Echo komore na (11, **27**, 11), (19, **28**, 10), (11, **28**, 19). Bedrock je na 30, a komora zauzima redove iy−2..iy. Bezbedna granica ostaje `minLayer = 20`. Postojeći testovi (`nest_shape`: ne dodiruju se, ništa iznad njih; `balance`: put kući < 60 s, 28 lestvi ≤ 40; `dev`: `/crystal`) moraju i dalje da prođu.
4. **Simulacija od trenutka krađe** (`tests/walker.spec.luau`, `echoRun` se prepravlja):
   - Echo već njuši kod zvona 1. U t = 0 igrač drži jaje.
   - Echo-model u testu prati novi tok: `notice` → `alert` → jurnjava; zvono u jurnjavi → let + `sniff`.
   - Penjanje je 0,7 × `CARRY_SPEED`. Okno je na +x ivici komore, kao sada, i ide do reda 19.
   - Svaki scenario ispisuje ishod, vreme i **razmak u stadima** (3D, Echo ↔ stopala) u trenutku kad igrač pređe vrh kristala:
     - **A:** lestve spremne, bez zastajanja → `above` i razmak 4–10 stada;
     - **B:** isto, ali zastane 2 s kod podnožja lestvi → `caught`;
     - **C:** usput zazvoni drugo zvono (ugao na putu, još u sekundi `alert`), pa zastane 2 s → `above`.
   - Ostaju i dva stara slučaja: „bez lestava i bez drugog zvona → uhvaćen“ i „dugi tunel ne spasava → uhvaćen“. Novi slučaj: krađa dok leti ka zvonu → `alert` počinje ≤ 0,5 s posle krađe.
   - **Podešavanje:** brojke iz stavki 1–3 su tvoje i ostaju. Ako sva tri scenarija ne prođu, prvo menjam `catchRange`, `aboveHold`, novo `chaseSniff` (njuškanje kod zvona u jurnjavi) i tačan red gnezda (27 ili 28). Svaku promenu tvoje brojke posebno javljam.

### Commit B: jasno je ko gura i zašto (stavka 6)
- U `listen()` se Echo prvo okrene ka igraču (`Walker.face`) i naćuli uši. Sva **puna** zvona mirno svetle (jači neon na `fill` plus `Highlight`, bez pulsiranja) dok traje upozorenje.
- `warnTime = 2`. Igrač dobija jedan toast na početku upozorenja: „Echo hears you! Ring a bell 🔔“. Samo guranje nema svoj toast, pa je i dalje jedna poruka; čuje se samo „boop“.
- Blago guranje, novi `kit.nudge(player, from, n)` u `Nests.luau`:
  - samo vodoravno, bez Y komponente;
  - kratak `LinearVelocity` (~0,35 s) koji igrača odgura **do ivice komore** (`EchoRules.pushDistance(center, half, pos)`), pa se ukloni;
  - jačina je u `Config.ECHO.push` (odvojeno od `Config.BADGER.push`).
- Posle guranja sledi `pushRest = 3` s bez novog guranja tog igrača: `EchoRules.warn(cfg, nearFor, sincePush)`. Isto blago guranje dobija i „Boop!“ kod zvona.
- Testovi `echo_rules.spec`: upozorenje traje ≥ 2 s, 3 s bez guranja posle guranja, `pushDistance` vodi do ivice i nikad preko nje, `ECHO.push ~= BADGER.push`.

### Commit C: oseća se da te juri i kad ne gledaš dole (stavka 5)
- Server u obe jurnjave (Badger i Echo) postavlja atribut igrača `ChasedBy = "Nest{i}"`, a briše ga sa `Chased`.
- Klijent: `src/client/ChasePressure.luau` i čisto `ChasePressureRules.luau`:
  - blizina 0..1 iz udaljenosti do PrimaryPart-a čuvara (`near = 4`, `far = 30` stada);
  - glatko približavanje (`rise = 0.4` s, spuštanje 1 s), bez pulsiranja i treperenja.
- Zvuk: 2D petlja čija jačina raste sa blizinom.
  - `Config.SOUNDS.echo_wings` i `badger_paws` imaju `id = ""`; jazavac nema krila, pa dobija tapkanje šapa.
  - `Sfx.loop` vraća ručku sa `setVolume` i `stop` (snore i dalje radi).
  - `config.spec` dobija izuzetak za imena sa praznim ID-jem koja čekaju izbor.
- Sjaj: 4 okvira po ivicama ekrana sa `UIGradient` (mekan prelaz, bez slike), ispod HUD-a.
  - Echo: ljubičasta `Config.CRYSTAL.glowColor`. Jazavac: topla narandžasta; jedan broj u `Config.PRESSURE`, ako hoćeš i njemu ljubičastu.
  - Najjače je providnost 0,55, pa sjaj nikad ne prekriva sliku.
- Testovi `chase_pressure.spec`: blizina 0 van `far` i 1 na `near`; ne skače više od dozvoljenog po frejmu (nema treperenja); posle jurnjave se gasi; prazan ID = tišina.

### Commit D: merenje penjanja u Studiju (stavka 7)
- `src/client/ClimbProbe.luau` (samo `RunService:IsStudio()`) i čisto `ClimbMeter.luau`.
- Dok je `Humanoid` u stanju `Climbing`, meri se uspon. Najbrži deo od ≥ 2 bloka (8 stada) ispisuje se u Output kad postavi novi rekord, na primer: `[climb] fastest 8.6 studs/s over 12 studs = 0.72 x WalkSpeed 12 (carrying); model assumes 0.7`.
- Testovi `climb_meter.spec`: računa samo neprekinuto penjanje, kraći deo od 8 stada se ne računa, rekord samo raste.

## Provera i kraj DELA 0
- Posle svakog commita: `rojo sourcemap`, `luau-lsp analyze` (nula grešaka u izlazu), `tests/run.sh` (`ALL TESTS PASSED`), `rojo build`. Na kraju `git push origin main`.
- Izveštaj: razmak, vreme i ishod za A, B i C iz ispisa testa, plus promenjene brojke.
- **Ručno u Studiju / na telefonu:**
  - stvarna brzina penjanja iz `[climb]` (pretpostavka je 0,7);
  - da li se „MY EGG! ❗“ vidi i čuje;
  - da li blago guranje stvarno staje na ivici (`LinearVelocity` i Humanoid);
  - da li zvona jasno svetle dok traje upozorenje;
  - sjaj ivica na telefonu, da ne smeta;
  - ID-jevi za krila i šape (dotle tišina);
  - dete ponovo proba Echo.

**STOP:** čekam „nastavi 4B“.

---

# DEO 1: Sesija 4B, iznenađenja i kolekcija

## Kontekst
Kopanje je sada predvidivo: blok → novčić. Pravilo 4 („nešto lepo na svakih 1–2 min“) za sada ispunjavaju samo jaja. Ova sesija dodaje blago u blokovima, retku detelinu, tajne sobe, muziku za jurnjavu i knjigu ljubimaca (Index, iz M3). Sve se dobija samo igranjem. Server odlučuje o svemu, a stari snimci rade i dalje.

Odluka (tvoj odgovor): blago se raspoređuje **pri pravljenju polja**, a uz to postoji **zaštita od suše**. Ona pretvara blok koji se upravo prvi put otkriva, tako da klijent ni tada ne zna ništa unapred.

Balans pre promene (`tests/balance.spec`, minuti: low | typical | average):
```
egg grass       3.0 |  3.0 |  3.0
Stone           6.8 |  5.0 |  5.0
egg clay       12.1 | 10.2 | 10.2
Iron           22.9 | 18.4 | 15.8
egg crystal    30.9 | 26.4 | 23.8
Crystal Shovel 39.1 | 30.6 | 27.9
```

## Zajedničke izmene u Dig-u (deo commita 1)
U `src/server/Services/Dig.luau` dodajem kuke, da Dig ne mora da zna za blago ni za sobe (izbegavamo kružne `require`):
- `Dig.onBeforeBuild(cb)`: poziva se posle `table.clear`, a pre pravljenja delova. Tu se raspoređuju blago i sobe.
- `Dig.setBlockHook(fn(part, ix, iy, iz))`: `makeBlock` je poziva za svaki novi deo. Tako blago dobija izgled i atribut **tek kad blok postane vidljiv** (lazy reveal već garantuje da dela nema dok blok nije pored vazduha).
- `Dig.onBreak(fn(player, ix, iy, iz, layer, newCells))`: `reveal()` vraća ćelije koje su upravo prvi put dobile deo. To treba zaštiti od suše.
- `Dig.setOpenHook(fn(ix, iy, iz): boolean)` i `Dig.carve(cells)` služe tajnim sobama (stavka 3).
- `Dig.isReserved(k)`: komore gnezda nikad ne dobijaju blago.

Slučajnost na serveru ide preko `Random.new()` po resetu, a ne preko heša kao `DigMath.glows`, jer bi heš klijent mogao da izračuna sam. Čista logika prima `rng: () -> number`, pa se testira u Luau CLI-ju.

---

## 1. Skriveno blago u blokovima (commit 1)
**Šta radi**
- `Config.TREASURE`: `every = 24` (u proseku 1 na 24 skrivena bloka, od iy 1 naniže, nikad u travi ni u bedrock-u).
- Vrste i težine: `gold` 70, `chest` 25, `fossil` 4 (`clover` dolazi u commitu 2).
- Vrednost = `layer.coins × mult` (gold ×8, chest ×25, fossil ×80). Primer, zlato / kovčeg / fosil: zemlja 8 / 25 / 80, glina 24 / 75 / 240, kristal 64 / 200 / 640. Dubina tako sama podiže vrednost.
- Zaštita od suše (`pity`), samo na serveru i samo u sesiji:
  - igrač koji još nije našao nijedno blago (`d.treasures == 0`) posle 4 razbijena bloka dobija zlatnu žilu u jednom bloku koji se baš tada prvi put otkriva. Ostaje sigurno u prve 2 min;
  - svi ostali: posle 150 s kopanja bez blaga, isto pravilo. Kopanjem se računa samo vreme u kom je igrač razbio blok u poslednjih 8 s.
- Blago dobija onaj ko razbije blok. Server mu isplaćuje novčiće, povećava `d.treasures` i šalje `Net "Treasure"` (vrsta, novčići, ćelija) samo njemu.
- Izgled:
  - server boji blok u boju vrste i daje mu atribut `Treasure`;
  - klijent (`TreasureFx`) na najbližih 8 takvih blokova (4 na telefonu) stavlja svetlucave neonske tačkice iz Pool-a, bez PointLight-a.
- Kad se blago razbije, kopač vidi kratak skok (≤ 1,2 s):
  - mala 3D figura (zlatna grudva, kovčežić, koska) iskoči, okrene se i nestane;
  - natpis „+64 💰 Gold!“ / „🎁 Chest!“ / „🦴 Fossil!“ je umesto običnog „+N“, ne kao toast;
  - zvuci `treasure_gold`, `treasure_chest`, `treasure_fossil` koriste već proverene ID-jeve (coin, cage_open, reveal_epic) sa drugom visinom tona, pa sigurno rade.

**Fajlovi**
- novi: `src/server/Services/TreasureRules.luau` (čisto: `roll`, `value`, `pity`), `src/server/Services/Treasure.luau`, `src/client/TreasureFx.luau`;
- izmene: `Dig.luau`, `Data.luau` (`treasures = 0`), `Net.luau` (`Treasure`), `Config.luau`, `DigFx.luau` (da ne crta dupli „+N“ za blago), `init.server/client`.

**Testovi:** `tests/treasure_rules.spec.luau`
- gustina na 10.000 bacanja je ~1/24;
- nema blaga u travi, bedrock-u ni rezervisanim ćelijama;
- vrednost raste sa dubinom;
- zaštita od suše radi posle 4 bloka i posle 150 s kopanja, ali ne dok igrač stoji;
- dobra ćelija za zaštitu je samo ona koja je upravo prvi put otkrivena.

**5 pravila**
1. Jasno: blok koji svetluca obećava nešto, a natpis kaže šta je i koliko vredi.
2. Pregledno: nema toasta; poruka je na samom bloku.
3. Ritam: mala radost usred mirnog kopanja.
4. Iznenađenje: u proseku jedno blago na 1–2 min, prvo sigurno u prve 2 min, a fosil je retka velika vest.
5. Uzbudljivo: veselo i kratko, bez bljeska.

**Samo u Studiju / na telefonu:** koliko se sjaj vidi u tunelu i kroz zidove; FPS na telefonu dok svetluca 4 bloka; da li se zvuk čuje preko kopanja; da li dete stvarno nađe prvo blago za < 2 min.

## 2. Zlatna detelina (commit 2)
**Šta radi**
- Nova vrsta blaga `clover`, težina 3 (≈ 1 na 45 min kopanja; češće u tajnim sobama).
- Snimak: `clover = false`. Najviše jedna; ako igrač već ima detelinu, dobija `layer.coins × 30` i poruku na bloku „🍀 You have one! +90 💰“.
- Sledeće otvoreno jaje: težine rare / epic / legendary ×2, pa se sve normalizuje (rare+ sa 15 % na 30 %). Čista funkcija `Eggs.rollRarity(weights)` ide u `src/server/Services/EggRules.luau`.
- HUD: ikonica 🍀 (atribut `Clover`) u redu sa 🔊, a mesto određuje Layout.
- Kad se potroši, poruka je u samom ekranu otvaranja, kao jedan red ispod retkosti: „🍀 Lucky clover used!“, a ikonica nestaje. Nema posebnog toasta, pa i dalje ide jedna poruka odjednom.

**Fajlovi:** `EggRules.luau` (novi), `Eggs.luau`, `Treasure.luau`, `Data.luau`, `Hud.luau`, `Layout.luau` (`clover` pravougaonik), `Reveal.luau` (dodatni argument `clover`), `Config.luau`.

**Testovi:**
- `egg_rules.spec`: sa detelinom rare+ je tačno 2× verovatnije, a zbir je i dalje 100 %;
- `layout.spec`: 🍀 ne preklapa ništa ni na jednom ekranu;
- `data.spec`: stari snimak dobija `clover = false`.

**5 pravila**
1. Jasno: ikonica pokazuje da je imaš, a ekran otvaranja kaže da je iskorišćena.
2. Pregledno: najviše jedna detelina, bez novih prozora.
3. Ritam: nada je lepša posle napete krađe.
4. Iznenađenje: retka, dobija se samo igranjem.
5. Uzbudljivo: nema gubitka.

**Samo u Studiju:** kako izgleda red u ekranu otvaranja na telefonu.

## 3. Tajne sobe (commit 3)
**Šta radi**
- `src/shared/SecretPlan.luau` (čisto) bira sobe posle svakog reseta: 3×3×2 (`half = 1, height = 2`), 4 sobe (2 u zemlji, 1 u glini, 1 u kristalu).
- Uslovi za mesto:
  - bar 1 ćelija od ivice polja;
  - iy ≥ 2, pa iznad sobe uvek ostaje zemlja;
  - iznad bedrock-a;
  - `NestShape.gap` ≥ 2 do svakog gnezda i do drugih soba.
- Soba je skrivena dok neko ne probije do nje. Njene ćelije su „pune“ i nemaju deo (lazy reveal), a čim neko razbije blok pored sobe, `setOpenHook` je otvori: sve ćelije postaju vazduh, pojave se zidovi i sadržaj. Klijent ništa ne zna unapred.
- Sadržaj:
  - 2–3 bloka blaga u zidovima, sa težinama koje favorizuju kovčeg, fosil i detelinu;
  - jedan mali svetleći ukras (pečurka ili kristal, neon, bez svetla);
  - sa šansom `eggChance = 0.25` jaje sloja bez čuvara (zemlja → Meadow, glina → Cave, kristal → Crystal).
- Jaje koristi postojeći tok Nests/Eggs kao gnezdo vrste `secret`:
  - `Guard/Secret.luau` ima `build` koji ništa ne radi;
  - nema snopa svetla ni natpisa;
  - folder se zove `Secret{i}`, a ne `Nest{i}`, pa ga `Guide` i `WorldSounds` nikad ne vide.
- Posle reseta se jaje uklanja. Ako neko nosi jaje iz sobe koja je nestala i ispusti ga, jaje nestaje uz poruku „The egg rolled away! 🥚“.
- Poruka „Secret room! 🤫“ se pojavljuje kad igrač prvi put uđe u sobu (po igraču i sobi, do reseta). Provera je ista petlja od 0,5 s kao u Nests.

**Fajlovi:**
- novi: `SecretPlan.luau`, `Services/Secrets.luau`, `Guard/Secret.luau`;
- izmene: `Nests.luau` (`Nests.addLoose/removeLoose`; kod sad pretpostavlja samo statična gnezda), `Dig.luau`, `Config.luau` (`SECRET`, `NEST_SHAPES.secret`).

**Testovi:** `secret_plan.spec`, na 500 seed-ova:
- sobe su uvek u polju, ne dodiruju gnezda, ivicu ni jedna drugu;
- broj soba po sloju je tačan;
- uvek postoji puna ćelija iznad sobe.

Dopuna `guide_target.spec`: strelica nikad ne pokazuje na `Secret*`.

**5 pravila**
1. Jasno: soba se otvori na udarac i poruka kaže šta je.
2. Pregledno: bez stuba i strelice, jedna poruka.
3. Ritam: tiho istraživanje između krađa.
4. Iznenađenje: nova mesta posle svakog reseta, retko i jaje.
5. Uzbudljivo: prazna, prijatna pećina, bez čuvara.

**Samo u Studiju:** osećaj kad se soba „otvori“, da Badger/Echo ne zapinju kroz otvorene sobe, da li je jaje bez čuvara previše lako za Crystal (možda manja šansa).

## 4. Napetost i olakšanje (commit 4)
**Muzika**
- `Config.SOUNDS.music_badger_chase` i `music_echo_chase` imaju `id = ""` i nova polja `loop = true, fadeIn = 0.4, fadeOut = 2.5`.
- Koristi ručku `Sfx.loop` (`setVolume`/`stop`) iz DELA 0 (commit C), pa muzika i krila/šape rade zajedno: krila i šape prate blizinu, a muzika prati samu jurnjavu.
- `src/client/Music.luau` i `MusicRules.luau` (čisto: atribut `Chased` → koja pesma, fade, muted) puštaju muziku 2D kroz istu SoundGroup (dugme za zvuk je utišava).
- Kad jurnjava prestane, muzika se utiša za 2,5 s, a čuvar ionako odmara 15 s.
- U `config.spec` izuzetak iz „no sound is silent“ važi samo za ova dva imena, dok ne izabereš ID.

**„SO CLOSE! 😅“**
- Badger i Echo za vreme jurnjave pamte najmanju vodoravnu udaljenost, i to tek 2 s posle starta, jer je na početku čuvar uvek blizu.
- `ChaseRules.escapeText(kind, why, closest, cfg)` vraća celu poruku o bekstvu. Sve postojeće poruke se sele ovde, pa je i dalje jedna poruka. Primer: „SO CLOSE! 😅 Badgers can't climb ladders 🪜“.
- Prag: `closeCall` = `catchRange + 1.5` stada.

**Opis muzike i reči za pretragu (Creator Store → Audio → Music)**
- **Jazavac:** smešna, poskočna potera iz crtaća. Pizzicato gudači, tuba ili fagot, „šunjajući“ ritam, 120–140 BPM, petlja bez pauze, 20–40 s, bez strašnih udaraca.
  Reči: `cartoon chase loop`, `sneaky pizzicato`, `funny chase`, `comedic tuba chase`, `silly run loop`.
- **Echo:** čarobna i lagano napeta. Celesta ili glockenspiel, meki bubnjevi, svetlucavi pad, 110–130 BPM, petlja bez pauze, bez dubokih horor tonova.
  Reči: `magic chase loop`, `fantasy sneaky`, `crystal cave adventure`, `glockenspiel chase`, `whimsical tension loop`.

**Testovi:**
- `music_rules.spec`: počinje sa jurnjavom, utišava se kad prestane, prazan ID = tišina, dva brza `Chased` ne pokreću dve pesme;
- `chase_rules.spec`: escapeText za sve razloge, sa i bez „SO CLOSE“.

**5 pravila**
1. Jasno: muzika znači „bežiš“, tišina znači „bezbedan si“.
2. Pregledno: i dalje jedna poruka.
3. Ritam: napetost, pa olakšanje.
4. Iznenađenje: „SO CLOSE!“ pretvara tesno bekstvo u priču.
5. Uzbudljivo: smešna, ne strašna muzika.

**Samo u Studiju / na telefonu:** jačina muzike prema zvucima, da li se utišavanje čuje kao olakšanje. Muzika se proverava tek kad ubaciš ID-jeve.

## 5. Index, knjiga ljubimaca (commit 5)
**Server (`Services/Index.luau`, čisto u `IndexRules.luau`)**
- Snimak:
  - `index = {}` (petId → `"new"` / `"seen"`);
  - `bookOpened = false`;
  - `cosmetics = {}` (id → uključeno ili ne).
- Migracija posle `Reconcile`: `IndexRules.migrate(d)` upisuje sve `d.pets` kao `"seen"`. Stari snimci se računaju, ali se ne ruše „NEW“ oznakama. Samo dugme jednom kaže „NEW“ dok se knjiga prvi put ne otvori.
- Posle svakog otvaranja jajeta server upisuje ljubimca (`"new"` ako ga nije bilo) i šalje `Net "Index"` (cela mapa + kozmetika).
- Klijent šalje `IndexSeen(eggId)` kad otvori stranu, a server proverava ID.
- Puna strana (5/5) daje nagradu jednom. Proverava se i pri učitavanju, za stare snimke koji su već puni, uz toast „📖 Meadow page full! 🌼 Flower Crown“.

**Kozmetičke nagrade (predlog; nikad sreća ni prihod)**
- **Meadow 5/5: 🌼 Flower Crown.** Venac od cvetića na glavi igrača (server, zavaren, bez sudara). Drugi ga vide.
- **Cave 5/5: ✨ Golden Shovel.** Zlatno sečivo lopate, ista snaga. U M5 se prodaju drugi skinovi, a ovaj se samo zaslužuje.
- **Crystal 5/5: 💎 Crystal Plot.** Kristali na stubovima ograde placa (neon, bez svetla) i 💎 pored imena u PlayerList-u.
- Svaka nagrada ima prekidač uključeno/isključeno na dnu svoje strane (`Net "Cosmetic"`).

**Klijent (`Index.luau` + čisto `IndexPlan.luau`)**
- Dugme 📖 je u redu sa 🔊 i 🍀 (Layout). Crvena oznaka „NEW“ se vidi kad postoji `"new"` ili dok knjiga nije otvorena.
- Prozor preko celog ekrana sa 3 kartice (Meadow, Cave, Crystal). Brojač „7/15“ je gore, a „3/5“ na svakoj kartici.
- 5 karata na strani:
  - otkriven ljubimac: ime, retkost u boji, „+N/s“ i oznaka NEW;
  - neotkriven: crna silueta (isti model, `ViewportFrame.ImageColor3 = crna`), „?“ i retkost.
- 3D se pravi samo za stranu koja se vidi: najviše 5 ViewportFrame-ova. Promena kartice i zatvaranje uništavaju modele. Sparkles i PointLight se skidaju (ViewportFrame ih ionako ne crta). Na telefonu nema okretanja; na računaru se polako okreće samo izabrana karta.
- Ekran otvaranja za novog ljubimca dobija mali znak „📖 NEW“ pored imena.

**Testovi:**
- `index_rules.spec`: migracija iz starih snimaka, puna strana daje nagradu tačno jednom, nagrada nikad ne menja prihod (Pets.rate ostaje isti), neispravan petId/eggId se ignoriše;
- `index_plan.spec`: brojači, silueta ili prikaz, NEW logika, najviše 5 modela;
- `layout.spec`: 📖 ne preklapa ništa;
- `data.spec`: stari snimak dobija nova polja.

**5 pravila**
1. Jasno: silueta i „?“ kažu šta još fali.
2. Pregledno: jedna strana odjednom.
3. Ritam: mirno listanje posle otvaranja jajeta.
4. Iznenađenje: nova slika u knjizi i nagrada za punu stranu.
5. Uzbudljivo: kolekcija, bez pritiska i bez prodaje.

**Samo u Studiju / na telefonu:** FPS i memorija sa 5 ViewportFrame-ova na telefonu, čitljivost karata na iPhone SE, da li dugme 📖 zaklanja nešto sa otvorenom listom igrača, venac na R6 i R15.

## 6. Balans (commit 6)
- `balance.spec` dobija `-- with:` za `TreasureRules` i `EggRules`.
- Svako putovanje dobija `revealed` (koliko blokova se otkrije: grass 35, clay 40, crystal 45) i `grab = 0.7` (koliko vidljivog blaga dete pokupi). Očekivano blago = `revealed / every × grab`, plus zaštita od suše; novčići = očekivana vrednost iz Config-a.
- Detelina: verovatnoća po putovanju × efekat na prosečan množilac jajeta.
- Novi testovi:
  - prvo jaje ostaje 3 min ± 20 %;
  - blago dolazi u proseku na 1–2 min kopanja na svim slojevima;
  - detelina malo menja tempo (< 5 %).
- Ispisujem tabelu **pre** (gore) i **posle**. Ako Stone padne ispod 4 min (granica je −20 %), smanjujem `mult` za zlato, a ne cenu lopate.

## 7. Dev komande (commit 7)
- `/treasure [gold|chest|fossil|clover]`: puni ćelije u krugu od 2 oko igrača. Vidljivi blokovi odmah dobiju izgled, skriveni ga dobiju kad se otkriju.
- `/clover`: daje detelinu; ako je već imaš, poruka „You already have one“.
- `/secret [n]`: teleport u sobu n (otvori je ako je zatvorena).
- Izmene: `Dev.luau`, `dev.spec` (parse i granice argumenata), CLAUDE.md lista komandi.

## Redosled, dokumentacija i provera
- Commiti idu tim redom (1 → 7). Svaki ažurira CLAUDE.md (novi moduli), a commit 5 i ROADMAP (M3: Index ✅, nova stavka „4B“).
- Pre svakog commita idu provere iz CLAUDE.md:
  ```
  rojo sourcemap default.project.json -o sourcemap.json
  luau-lsp analyze --definitions=globalTypes.d.luau --sourcemap=sourcemap.json --ignore="src/server/Packages/**" src
  tests/run.sh
  rojo build default.project.json -o dig-game.rbxl
  ```
  Treba nula grešaka u izlazu (ne samo exit kod) i `ALL TESTS PASSED`.
- Tvoja provera u Studiju (Play) je na kraju, kad /treasure, /clover i /secret već postoje. Ključne provere su gore pod „Samo u Studiju / na telefonu“ za svaku stavku. Sve ostalo pokrivaju testovi.
