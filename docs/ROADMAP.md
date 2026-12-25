# Roadmap

Kratko: šta je urađeno, šta sledi i kad je koja faza gotova. Sve brojke za balans su u `src/shared/Config.luau`, ne ovde.

**Glavna ideja: „Outsmart the guardian“.** Svaka nova stvar treba da je pojača.

**Pravilo prodaje: „Uvek znaš šta kupuješ.“**
- Ne prodajemo sreću, jaja, slučajne nagrade ni novčiće.
- Sreća se dobija samo igranjem.
- Bez odbrojavanja koje pritiska i bez iskačućih ponuda.

## M1 — Vertikalni presek ✅
- Polje 24×24×21: trava, zemlja, glina, bedrock. Lestve, reset polja na 15 min.
- Dva čuvara: **jazavac** (strpljenje: „zamrzni se“) i **krtica** (pamćenje: ponovi redosled svetala).
- 2 jajeta × 5 ljubimaca (po jedan za svaku retkost), 3 inkubatora, prihod/s.
- 4 lopate, traka cilja sa 6 koraka (posle M3: 8), snimanje (ProfileStore).

## M2 — Prvih 5 minuta
- HUD bez preklapanja na telefonu + naša lista igrača.
- Kopanje dodirom samo kad je namerno (tap = udarac, držanje = kopanje).
- Strelica do trenutnog cilja: jama, gnezdo, plac, inkubator, prodavnica.
- Dugme Home (ne radi dok nosiš jaje).
- Ciljevi se ne zaglavljuju; jaje se uzima samo iz komore.
- Onboarding funnel u AnalyticsService (ulazak + 6 ciljeva).
- Posle toga: tuning prema podacima. Cilj: prvo jaje za < 3 min.

**Gotovo kad:** 5 dece na telefonu i tabletu stigne do koraka 6 bez objašnjavanja.

## M3 — Dubina i kolekcija
- ✅ **Kristalni sloj** ispod gline (iy 20–29, traži Iron Shovel), bedrock na iy 30. Svetleći kristali i tamnija, čarobna atmosfera (budžet svetala na telefonu).
- ✅ **Echo** (sesija 4A): slepi kristalni zmaj, 3 gnezda. Zvono ga odvuče, jaje se uzima dok njuši, beži se izlaskom iz kristalnog sloja.
- ✅ **Crystal Egg** + 5 ljubimaca (Glow Snail, Crystal Bat, Gem Crab, Star Axolotl, Prism Phoenix).
- ✅ Ciljevi 7–8 (Iron Shovel → Crystal Egg), lestve po 3 na tap, dev komande za testiranje.
- ✅ Balans: model vremena u `tests/balance.spec.luau` (tipično: prvo jaje 3, Stone 5, Cave 10, Iron 18, Crystal jaje 26 min).
- **Još 1 čuvar:**
  - jednog smišlja **Viktor**;
  - zagonetka *prostora* (ogledala ili „Sokoban-lite“) ostaje kandidat.
- **Povratak sa dubine:** model kaže ~20–31 s (< 60 s), lift nije potreban. Izmeriti u Studiju; ako je > 60 s, lift u 4B.
- **Index:** knjiga svih ljubimaca × retkosti. Puna stranica donosi nagradu (kozmetika ili bedž, nikad sreća).

**Gotovo kad:** svaki čuvar je zagonetka, ne test refleksa ni grind.

## M4 — Krađa u paru
Radi se **pre objave**.
- Jedan igrač odvlači čuvara, drugi uzima jaje.
- Nagradu dobijaju oba igrača.

Kako pojačava glavnu ideju: čuvara sad prevarite zajedno, a dogovor je deo zagonetke.

Pet pravila:
1. Jasno: svako zna svoju ulogu (odvlači / uzima) i zašto je uspelo.
2. Pregledno: i dalje jedan cilj — iznesi jaje.
3. Ritam: napeta krađa za dvoje, pa zajedničko olakšanje kod inkubatora.
4. Iznenađenje: prijatelj otkrije trik koji ti nisi video.
5. Uzbudljivo, ne strašno: čuvar juri onog ko ga mami, i to je smešno.

**Gotovo kad:** dvoje dece bez objašnjavanja ukradu jaje zajedno i oboje dobiju nagradu.

## M5 — Objava i zarada
- **Prodaja** (prema pravilu prodaje gore):
  - privatni serveri;
  - +1 inkubator;
  - skinovi lopata;
  - šeširi za ljubimce;
  - teme placa;
  - tragovi.
- **Objava:** ikonica i sličice, auto-prevod, soft launch.
- **Merenje:** D1/D7 i dužina sesije u Analytics.

### Pristup igračima ispod 16 („Roblox Kids & Select“)
Stanje provereno 23.12.2026. Pravila se često menjaju, pa ih pre objave treba proveriti ponovo u Creator Hub → igra → Publish Settings → Manage Audience.

- **Verifikacija naloga koji objavljuje:**
  - 18+: vladin ID;
  - ispod 18: procena starosti po licu (od 11.9.2026);
  - obavezna je 2FA.
- **Depozit** — jednokratan, povratan, po igri. Jedna od tri opcije:
  - 1.000 Robux. Vraća se ako igra 60 dana zadrži 25 highly engaged igrača bez moderacije;
  - ili aktivan Roblox Plus/Premium 2 uzastopna meseca;
  - ili ubrzani pregled za 50.000 Robux: pregled ~48 h, povrat se traži posle 90 dana.
- **Prag za otključavanje:** 100 highly engaged, age-checked igrača. Prag je spušten sa 250, a uvođenje je počelo 19.11.2026 i traje nekoliko nedelja. Prozor od 60 dana za ovaj prag nije zvanično potvrđen.
- **Zadržavanje:** 25 highly engaged igrača.
- **Upitnik:** ceo Content Ratings upitnik, uz ocenu Minimal, Mild ili Moderate (9+).
- **Naš plan:** igra je prvo dostupna samo za 16+. Kad pređemo 100 igrača, otključavamo i mlađe.

Izvori:
- https://create.roblox.com/docs/production/publishing/publish-experiences-and-places
- https://devforum.roblox.com/t/making-publishing-easier-our-vision-and-whats-coming/4865780 (11.9.2026)
- https://devforum.roblox.com/t/a-simpler-path-to-publish-plus-invite-early-testers/4930524 (12.10.2026, dopuna 19.11.2026)

**Gotovo kad:** igra je javno objavljena, a zatim i otključana za igrače ispod 16.

## Posle objave
- Novi čuvar svake 2–3 nedelje, uz kozmetički paket.
