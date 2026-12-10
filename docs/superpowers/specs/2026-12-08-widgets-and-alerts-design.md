# Widgety a upozornění na události

Datum: 2026-12-08. Navazuje na `2026-11-17-daybook-design.md`, který widgety a vlastní notifikace z první verze vyřadil.

## 1. Cíl

Daybook ukáže nejbližší události ve widgetech na zamykací obrazovce, na ploše iPhonu a iPadu a na Macu, a sám upozorní na události před jejich začátkem. Obojí se řídí stejným pravidlem viditelnosti jako kalendář v aplikaci: co je v Daybooku skryté, neobjeví se ani ve widgetu, ani v upozornění.

Skrývání má přednost před úplností. Když si widget nebo plánovač upozornění není jistý, co je skryté, neukáže nic.

## 2. Rozsah

V rozsahu:

- jedno sdílené pravidlo viditelnosti v `DaybookCore` a jeho předání mimo aplikaci,
- čtyři widgety na zamykací obrazovku pro iOS a iPadOS,
- widgety na plochu pro iOS a iPadOS a tytéž widgety na Macu (plocha a Oznamovací centrum),
- vlastní upozornění Daybooku na události, na iOS i na Macu.

Mimo rozsah:

- Apple Připomínky (`EKReminder`) a vlastní úkoly,
- widgety na hodinkách, interaktivní widgety, widget s měsíční mřížkou,
- akce v upozornění (odložit, přijmout), ranní přehled, nastavení upozornění po kalendářích,
- nový filtr odmítnutých událostí; aplikace je dnes neskrývá a tady se to nemění.

## 3. Pravidlo viditelnosti

Dnes se pravidlo skládá na třech místech: `AppModel.visibleEvents(in:)`, `AppModel.isVisible(_:)` a `SearchModel`. Vstupy má čtyři:

| Vstup | Kde je dnes uložen |
|---|---|
| vypnuté kalendáře | `UserDefaults`, klíč `hiddenCalendarIDs` |
| filtr kategorií v panelu včetně „Bez kategorie“ | `UserDefaults`, klíč `categoryFilter` |
| kategorie označené jako skryté | SwiftData, `CategoryRecord.isHidden` |
| skrývání zrušených schůzek | `UserDefaults`, klíč `hidesCanceledEvents` |

K tomu přiřazení kategorií k událostem (`CategoryAssignments`) a pořadí kategorií, podle kterých se určuje kategorie události.

### 3.1 Jeden typ

V `DaybookCore` vznikne hodnotový typ `VisibilityRule` (`Codable`, `Equatable`, `Sendable`), který drží všechny vstupy a nabízí:

- `visibleEvents(_ events: [EventInfo]) -> [EventInfo]`
- `isVisible(_ event: EventInfo) -> Bool`

Obě funkce dávají pro stejnou událost stejnou odpověď; `visibleEvents` je definována přes `isVisible`.

`AppModel` obě svá místa nahradí voláním `VisibilityRule`. Vyhledávání si ponechá záměrnou odchylku (zrušené skrývá podle předvolby bez ohledu na „Hledat i ve vypnutých“, skryté kategorie neuplatňuje, umí hledat i ve vypnutých), ale staví ji ze stejných dílů.

### 3.2 Odkrytí okem

Dočasné odkrytí skrytých kategorií (`AppModel.revealsHiddenCategories`) platí jen uvnitř aplikace. Do `VisibilityRule`, které odchází mimo aplikaci, se nikdy nepromítne: ve widgetech a v upozorněních jsou skryté kategorie skryté vždy.

## 4. Milník M6: sdílený základ

### 4.1 App Group

Nová skupina `group.app.trim.daybook` v entitlements aplikace pro iOS i macOS. Na Macu se plán M6 nejdřív přesvědčí, že sandboxovaná aplikace kontejner skupiny s tímto identifikátorem opravdu otevře (extension se ověří v M7, kdy vznikne); kdyby ne, použije se tam tvar s prefixem týmu `XZR6HSC88P.app.trim.daybook`.

Po ověření: iOS používá `group.app.trim.daybook`, Mac `XZR6HSC88P.app.trim.daybook`. Sandboxovaná aplikace na Macu kontejner s identifikátorem `group.app.trim.daybook` otevřela, ale macOS profil týmu tuto skupinu neautorizuje, takže Mac zůstává u tvaru s prefixem týmu.

### 4.2 Snímek pravidla

Aplikace zapisuje `VisibilityRule` jako JSON do souboru `visibility.json` v kontejneru skupiny. Soubor obsahuje číslo verze formátu a zapisuje se atomicky.

Vedle pravidla nese snímek i to, co widgety na ploše potřebují ke kreslení: kategorie s barvou, symbolem a příznakem, že přebíjejí barvu kalendáře, a zvolené barevné téma. Barvy kalendářů bere widget z EventKitu.

Zápis proběhne po každé změně kteréhokoli vstupu:

- vypnutí nebo zapnutí kalendáře,
- změna filtru kategorií,
- změna přepínače zrušených schůzek,
- změna barevného tématu,
- změna kategorií nebo přiřazení, včetně změn, které přijdou přes iCloud na pozadí (aplikaci budí push od CloudKitu, který už má povolený).

Sdílí se vstupy pravidla, ne seznam viditelných událostí. Widget čte události z EventKitu sám, takže jsou aktuální i tehdy, když aplikace dlouho neběžela.

Zavržené varianty:

- Aplikace zapisuje hotový seznam viditelných událostí. Widget by ukazoval stav z posledního spuštění aplikace.
- Přesun SwiftData storu do kontejneru skupiny. Znamená migraci storu synchronizovaného přes CloudKit, tedy riziko pro data kategorií.

### 4.3 Když snímek chybí

Čtení vrací buď platné pravidlo, nebo „neznámo“. Neznámo nastane, když soubor chybí, nejde přečíst nebo má neznámou verzi. V tom případě widget neukáže žádnou událost a vyzve k otevření Daybooku. Nikdy se nepoužije prázdné pravidlo, které by ukázalo všechno.

Aplikace snímek nezapíše a existující soubor smaže, když nemá jistotu, že přečetla všechny kategorie a přiřazení:

- kategorie jsou jen v nouzovém úložišti v paměti, protože se neotevřel žádný soubor,
- běží náhradní lokální store místo synchronizovaného, který se neotevřel,
- čtení kategorií nebo přiřazení selhalo,
- synchronizovaný store s přihlášeným iCloudem ještě na tomto zařízení nedokončil první úspěšný import z iCloudu (nové zařízení, nová instalace, jiný účet, nový soubor storu, i první spuštění po aktualizaci). Dokončený import si aplikace pamatuje pro konkrétní soubor storu; změna účtu nebo odhlášení iCloudu ho zapomene. Import, který skončí chybou, stav nemění.

Jakmile čtení zase spolehlivé je, aplikace snímek zapíše. Synchronizovaný store bez přihlášeného iCloudu a zvolený lokální store nic neimportují, takže se na ně podmínka importu nevztahuje. Dokud u synchronizovaného storu bez dokončeného importu nepřišla odpověď o stavu iCloud účtu, aplikace soubor nechá, jak je (nezapíše ho ani nesmaže); když odpověď nepřijde do 10 sekund nebo skončí chybou, platí to jako nejistý účet a soubor se smaže.

### 4.4 Demo režim

Demo režim (`-demo`) snímek nezapisuje, aby nepřepsal skutečný stav uživatele.

## 5. Milník M7: widgety

### 5.1 Target

Nová extension `DaybookWidgets` v `project.yml`, pro iOS i macOS, bundle ID `app.trim.daybook.widgets`. Linkuje `DaybookCore`, má entitlement skupiny a vlastní `NSCalendarsFullAccessUsageDescription`. Převod `EKEvent` na `EventInfo` se s aplikací sdílí, nekopíruje.

Extension čte EventKit s oprávněním, které uživatel dal aplikaci. Bez přístupu ke kalendáři ukáže stejnou výzvu jako při chybějícím snímku.

### 5.2 Widgety na zamykací obrazovku

Jen iOS a iPadOS.

| Widget | Tvar | Obsah |
|---|---|---|
| Příští událost | obdélník | název, čas a místo příští události |
| Dnešní agenda | obdélník | až tři řádky, každý s časem a názvem |
| Řádek | text nad hodinami | čas a název příští události |
| Kulatý | kruh | čas příští události, bez názvu |

Příští událost se určuje takto, vždy jen z viditelných událostí s časem:

1. nejbližší událost, která dnes ještě nezačala,
2. jinak událost, která právě běží,
3. jinak první událost zítřka,
4. jinak text „Nic v plánu“ (kulatý widget ukáže pomlčku).

Agenda na zamykací obrazovce ukazuje jen dnešní události s časem, které ještě neskončily. Celodenní události ukáže jen tehdy, když žádná taková nezbývá (dnes žádná není, nebo už všechny skončily), a nikdy ne spolu s událostmi s časem. Když nejsou ani jedny, ukáže „Nic v plánu“.

Zamykací obrazovka kreslí widgety jednobarevně, barvy kalendářů a kategorií se tam neuplatní.

### 5.3 Widgety na plochu a na Mac

Stejné tři widgety na iOS, iPadOS i macOS:

| Widget | Velikost | Obsah |
|---|---|---|
| Příští událost | malý | datum, příští událost s časem a místem, pod ní jedna až dvě další |
| Agenda | střední | dnešní události s časem, které ještě neskončily, a celodenní |
| Agenda | velký | dnešek a další dny, dokud je místo; každý den s nadpisem |

Příští událost se určuje stejně jako v 5.2. Widgety ukazují jen události, které ještě neskončily; proběhlé události dne v nich nejsou. Den bez viditelných událostí ukáže „Nic v plánu“; velká agenda prázdné dny vynechá.

Kreslí se jazykem aplikace: linka v barvě kalendáře, barva a šrafování kategorie, zvolené barevné téma, světlý i tmavý režim. Kód barev a tématu se s aplikací sdílí. V tónovaném a průhledném režimu plochy, kde systém barvy odebírá, se widget spolehne na tvar a inkoust, ne na odstín.

Pravidlo „nic není skryté“ widget dodržet nemůže, protože má pevnou velikost. Když se události nevejdou, poslední řádek řekne, kolik jich ještě je.

Vzhled všech widgetů projde přes Impeccable a doplní se do `DESIGN.md`.

### 5.4 Časová osa

Sestavení časové osy je čistá funkce v `DaybookCore`: z viditelných událostí, aktuálního času a kalendáře vrátí stavy pro okamžik „teď“, pro začátek a konec každé dnešní události a pro půlnoc. Po půlnoci si systém vyžádá novou osu.

Aplikace navíc osy obnoví po každém zápisu snímku a po změně kalendáře, pokud zrovna běží.

### 5.5 Otevření události

Widget na zamykací obrazovce a malý widget na ploše mají jediný cíl klepnutí, a to celý. Klepnutí otevře Daybook přes URL schéma `daybook://`: Příští událost, Řádek a Kulatý otevřou příští událost stávajícím `AppModel.open(_:)`, Dnešní agenda otevře dnešní den. Malý widget na ploše otevře příští událost. Ve střední a velké agendě otevírá každý řádek svou událost a nadpis dne svůj den.

### 5.6 Lokalizace

Extension má vlastní String Catalog v češtině a angličtině. Generátor `scripts/make-string-catalogs.py` se rozšíří, aby ho pokryl stejným způsobem jako katalog aplikace.

## 6. Milník M8: upozornění

### 6.1 Čas upozornění

Daybook pošle upozornění v časech, které jsou u události nastaveny jako upozornění (`EKAlarm`). Vlastní výchozí předstih nezavádí.

Dnes `EventInfo` nese jen první relativní upozornění. Rozšíří se tak, aby neslo všechna časová upozornění události, relativní i s pevným časem. Upozornění podle polohy se ignorují. Editor události se nemění a dál upravuje jen první upozornění.

### 6.2 Plánovač

Čistá funkce v `DaybookCore`: z událostí, `VisibilityRule`, aktuálního času a limitu vrátí seznam upozornění k naplánování. Bere jen viditelné události a jen upozornění, jejichž čas teprve přijde. Řadí je podle času a vrátí nejbližších 60; limit iOS je 64 čekajících upozornění a rezerva zůstává volná.

Každé upozornění má stálý identifikátor složený z `externalID` události, začátku výskytu a času upozornění. Aplikace porovná plán s tím, co systém už má naplánované, přebytečná upozornění zruší a chybějící přidá.

Obsah upozornění: název události, čas a místo. Název kalendáře se neuvádí. Klepnutí otevře událost v Daybooku. Když aplikace běží v popředí, upozornění se zobrazí jako banner.

### 6.3 Kdy se plánuje

- při spuštění a při návratu do popředí,
- po změně kalendáře (`EKEventStoreChanged`),
- po změně pravidla viditelnosti,
- po synchronizaci kategorií z iCloudu,
- po změně času nebo časového pásma,
- na iOS navíc při občasném probuzení systémem (`BGAppRefreshTask`); na Macu jen za běhu aplikace.

### 6.4 Nastavení

Přepínač „Upozornění Daybooku“ v Nastavení, uložený v `UserDefaults` pro dané zařízení, ve výchozím stavu vypnutý.

Zapnutí požádá o oprávnění k oznámením. Při odmítnutí zůstane přepínač vypnutý a Nastavení řekne, kde oprávnění povolit. Vypnutí zruší všechna čekající upozornění.

Pod přepínačem stojí dvě věty:

- že systémový Kalendář posílá svá upozornění dál a je potřeba je vypnout v Nastavení systému, jinak přijdou dvakrát,
- že Daybook plánuje upozornění sám, takže změnu události z jiného zařízení zachytí až při svém příštím probuzení.

### 6.5 Známé omezení

Upozornění plánuje aplikace, ne systém. Když někdo událost přidá nebo přesune na jiném zařízení a Daybook se mezitím neprobudí, upozornění nepřijde nebo přijde ve starém čase. Systém aplikaci na pozadí budí nepravidelně a bez záruky.

Skrývání tím netrpí: mění se v Daybooku a plán se přepočítá okamžitě, u kategorií z jiného zařízení po příchodu synchronizace.

## 7. Testy

Unit testy v `DaybookCoreTests`:

- `VisibilityRule`: každý vstup zvlášť a jejich kombinace; shoda `isVisible` a `visibleEvents`; stejné výsledky jako dosavadní logika `AppModel` na demo datech,
- snímek: zápis a čtení, chybějící soubor, poškozený soubor a neznámá verze vracejí „neznámo“,
- časová osa widgetu: pořadí pravidel pro příští událost, přechod přes půlnoc, den bez událostí, skrytá událost se neobjeví, počet událostí, které se nevešly,
- plánovač upozornění: skryté a zrušené události vypadnou, proběhlé časy vypadnou, limit, stálost identifikátorů, více upozornění u jedné události.

Na zařízení nebo v simulátoru se ověří: přidání widgetů na zamykací obrazovku, na plochu a na Macu, čtení kontejneru skupiny na Macu, všechna barevná témata ve světlém i tmavém režimu, tónovaný režim plochy, výzva při chybějícím snímku, zmizení události po vypnutí kalendáře a po skrytí kategorie, doručení upozornění a jeho zrušení po skrytí události.

## 8. Pořadí a závislosti

1. **M6** sdílený základ. Bez viditelné změny pro uživatele kromě toho, že pravidlo je na jednom místě.
2. **M7** widgety. Závisí na M6.
3. **M8** upozornění. Závisí na `VisibilityRule` z M6, na widgetech ne.

Každý milník dostane vlastní plán v `docs/superpowers/plans/`.

Kroky, které udělá vlastník účtu: registrace skupiny `group.app.trim.daybook` a App ID extension ve vývojářském účtu (automatické podepisování je obvykle vytvoří samo) a nasazení případných změn do TestFlightu.

`PRODUCT.md` se po dokončení upraví: widgety a upozornění přestanou být vedeny jako nerozhodnuté.
