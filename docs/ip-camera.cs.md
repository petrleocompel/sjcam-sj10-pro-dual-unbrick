# IP kamera přes WiFi (RTSP)

English: [ip-camera.md](ip-camera.md)

> **Stav: funguje na jedné kameře, se dvěma známými slabinami.** Kamera se skriptem z SD karty
> připojí k domácí WiFi síti, poskytuje RTSP, běží z napájení přes USB bez baterie a už se sama
> nevypíná. Firmware WiFi čipu občas padá (šestkrát za jeden den zkoušení, po 15 až 105 minutách);
> skript to pozná a WiFi obnoví. Obnova byla vidět v chodu při dvou skutečných pádech, se starší,
> pomalejší podobou skriptu. Podoba zveřejněná tady byla zkoušená jen se simulovanými pády.
> Skripty: [`sdcard/ip-camera/`](../sdcard/ip-camera/), nástroje:
> [`tools/ipcam/`](../tools/ipcam/).

Cíl: používat kameru jako IP kameru přes WiFi, napájenou z USB, bez baterie, s RTSP serverem, který
linuxová část firmwaru už obsahuje. Bez změny firmwaru a bez zápisu do flash.

Všechno na této stránce bylo pozorováno na jedné kameře s firmwarem **V0.2.5 (2023.04.21)**,
s jedním domácím routerem a během jednoho dne zkoušení. Adresy platí jen pro tento firmware.

## Co firmware už nabízí

- Linuxová část při startu spouští `AmbaRTSPServer`. Aplikace kamery pro něj pár vteřin po startu
  spustí živý náhled ([usb-webcam.cs.md](usb-webcam.cs.md)).
- Obraz je na `rtsp://<address>/live` (v binárním souboru je ještě druhé jméno, `liveMain`, to se
  nezkoušelo). Naměřeno: H.264, 1280×720, 29,97 sn./s, asi 0,8 Mb/s.
- Skripty pro WiFi jsou v `/usr/local/share/script/`: `wifi_start.sh`, `sta_start.sh` (režim klienta
  s `wpa_supplicant` a `udhcpc`), `load.sh` / `unload.sh` (nahrají a odeberou ovladač `bcmdhd`).
  Čtou `/pref/wifi.conf`; výchozí soubor ve stejném adresáři má `WIFI_MODE=ap`.
- WiFi čip je Broadcom BCM4345 na SDIO (`chipnum 0x4345`, revize 9; firmware čipu 7.45.96.123,
  soubor `fw_bcm43456c5_ag_apsta.bin`; ovladač `bcmdhd` 100.10.545.16). `wl bands` hlásí `b a`:
  čip pracuje na **2,4 GHz i 5 GHz**. Nastavená země je `JP`. Ovladač hlásí `WL_REG_ON=-1`: Linux
  nemá žádné GPIO, kterým by přepínal napájení čipu.
- Nástroj `wl` je v kořenovém souborovém systému. BusyBox má `wget`, `tftp`, `md5sum`, `wpa_cli`,
  `devmem`; `paste` nemá.
- Běží telnet server s **přihlášením roota bez hesla**.
- Na portu 80 běží webový server (`cherokee`) a **`/var/www/DCIM` je kořen SD karty**. Viz
  [Zabezpečení](#security).

## Jak se skript připojí k síti

`autoexec.ash` (RTOS) počká na Linux a spustí `ipcam.sh` přes
`t ipc rpc clnt exec2 '...'` ([sd-card-scripting.cs.md](sd-card-scripting.cs.md)). `ipcam.sh` potom:

1. zkopíruje výchozí `wifi.conf` do `/tmp`, nastaví `WIFI_MODE=sta` a `STA_SKIP_SCAN=no` a přidá
   `ESSID` a `PASSWORD` z `ipcam.conf` na kartě;
2. udělá si kopii `wifi_start.sh`, ve které je `/pref/wifi.conf` nahrazený souborem v `/tmp`,
   a spustí ji. Na vlastní konfiguraci firmwaru v `/pref` se nesahá (na této kameře je `/pref`
   disk v RAM; startovací skript firmwaru by ho navázal na vnitřní flash disk, kdyby na něm
   existovala složka `pref`);
3. zkusí síť `ESSID2` se stejným heslem, když se k první nedá připojit;
4. vypne úsporný režim WiFi (`wl PM 0`) a drží ho vypnutý;
5. zastaví telnet (`TELNET=no`) a webový server (pokud není `WEB=yes`);
6. zůstane ve smyčce, která kameře nedovolí se vypnout a po selhání WiFi obnoví. Obojí je popsané
   níže.

Při posledních bězích měla kamera adresu v době, kdy Linux běžel 20 až 31 s, tedy 8 až 19 s po
spuštění skriptu.

`autoexec.ash` také spouští `t app test uvc 1`. Bez toho počítač na USB kabelu přepne kameru do
režimu čtečky karet, čímž se zastaví živý náhled a s ním i přenos.

Heslo se z `ipcam.log` odfiltruje. Skript `sta_start.sh` z firmwaru kopíruje vygenerovaný
`wpa_supplicant.conf` (i s heslem) na kartu, pokud na ní existuje složka `MISC`; na kartu bez této
složky se taková kopie neuloží.

<a id="auto-power-off-without-a-battery"></a>
## Automatické vypnutí bez baterie

Kamera má v menu nastavení „automatické vypnutí“. Pokazily se s ním dvě věci:

- S aktivním nastavením se kamera sama vypnula pár minut po posledním stisku tlačítka nebo dotyku
  displeje.
- Vypnutí v menu **nevydrželo**. Po dalším startu bylo nastavení zase aktivní, se 3 minutami.
  Kamera běží bez baterie a vypíná se odpojením napájení z USB, takže aplikace se nikdy nedostane
  k uložení nastavení. To je předpokládaný důvod; dál se nezkoumal.

Co dělá firmware (obraz `sys`, viz [firmware-analysis.cs.md](firmware-analysis.cs.md)):

| Adresa | Co |
|---|---|
| `0x89b5c` | Obsluha časovače, běží jednou za vteřinu |
| `0x42544b0` | Její stavová struktura |
| `0x42544b4` (`+4`) | 1, dokud je časovač zaregistrovaný |
| `0x42544b8` (`+8`) | Režim: 1 = 180 s, 2 = 300 s, 3 = 600 s, jakákoli jiná hodnota = `0xffff` s |
| `0x42544bc` (`+0xc`) | Dosud napočítané vteřiny nečinnosti |
| `0x89c30` | Nastavuje režim; režim 0 časovač odregistruje |
| `0x89cd0` | Vynuluje počítadlo |
| `0x34444` | Kontrola aktivity, kterou obsluha volá |
| `0xE0010011` | Zpráva o vypnutí, odeslaná, když počítadlo dosáhne limitu (zpracovává se poblíž `0x85f4c`) |

Oprava má dvě části:

- `autoexec.ash` zapíše 0 do slova s režimem (`writel 0x42544b8 0x0`), čímž se limit zvedne na
  `0xffff` vteřin (asi 18 hodin).
- `ipcam.sh` každých 20 s zapíše z Linuxu 0 do počítadla (`devmem 0x42544bc 32 0`). Linuxové
  `/dev/mem` dosáhne na paměť RTOS na stejných adresách. Před prvním zápisem skript porovná dvě
  slova kódu obsluhy (`0x89b68` = `0xE3500002`, `0x89b6c` = `0x089DA818`); na jakémkoli jiném
  firmwaru se liší a skript nechá paměť být.

S tím kamera běžela 108 minut a později 3,5 hodiny (12 900 s), dokud nebyla ručně restartována;
záznam sledování ukazuje, že počítadlo nikdy nebylo nad 29.

<a id="the-wifi-chips-firmware-crashes"></a>
## Firmware WiFi čipu padá

Najít tohle zabralo většinu dne, protože zvenku vypadá každé selhání stejně: přenos se zastaví
a kamera přestane v síti odpovídat. Kamera sama běží dál; displej je tmavý jen kvůli spořiči
a po dotyku ukáže živý obraz.

Co se děje, podle výpisu jádra (ovladač nahraný s `dhd_msg_level=0x01`, což dělá `DIAG=yes`):

```
[dhd] INTERNAL ERROR: FIRMWARE HALTED : set BUS DOWN
[dhd] CONSOLE: TRAP 4(25fec0): pc 1b233e, lr 1b233b, sp 25ff18, cpsr 6000019f, spsr 600001bf
[dhd] CONSOLE: 001639.616   dfsr 80d, dfar 0
Dongle trap type 0x4 @ epc 0x1b233e, cpsr 0x6000019f, spsr 0x600001bf, sp 0x25ff18, lp 0x1b233b, ...
[dhd] CFG80211-ERROR) wl_cfg80211_hang : In : chip crash eventing, reason=0x8002
```

- Vlastní firmware čipu skončí výjimkou data abort na adrese 0 (`dfar 0`), na stejném programovém
  čítači (`1b233e`) v obou pádech, u kterých byl zachycen výpis pádu.
- Potom každý příkaz pro čip skončí vypršením času (`dhd_bus_rxctl: resumed on timeout`,
  chyba −110) a `wl` odpovídá `wl driver adapter not found`.
- Před pádem ukazuje konzole čipu každých 30 s
  `wlc_wsec_recvdata_decrypt ICV error using key index 1, dropping multicast frame ... from <AP>`.
  Jestli to souvisí, se neví.
- Pozorováno šestkrát, 869 s, 918 s, 1030 s, asi 1400 s, 1652 s a 6294 s po startu.

**Spouštěč není známý.** Vyloučeno: zdroj napájení (stalo se to na USB portu počítače i na
nabíječce 5 V / 30 W), diagnostické výpisy paměti a RTOS. Kandidáti, kteří nebyli od sebe
oddělení: teplo (kamera se zahřívá), kanál DFS, vypnutý úsporný režim, chyby skupinového klíče
uvedené výše. Dřívější domněnka, že RTOS zastavuje WiFi 15 minut poté, co Linux ohlásí „síť
připravena“, se **nepotvrdila**; skript to hlášení přesto dál potlačuje
(`SendToRTOS net_ready 1`), což ničemu neškodí.

### Obnova

Hlídací smyčka v `ipcam.sh` se každých 5 s zeptá čipu na jeho úsporný režim. Pozor, `wl` vypisuje
chybovou zprávu na standardní výstup, takže skript kontroluje, že odpověď je číslo. Když čip
neodpoví:

1. Ovladač se odebere (`unload.sh`). Na spadlém čipu to zabere asi 36 s čekání na vypršení časových
   limitů.
2. SDIO karta se „vytáhne“ a „zasune“ přes `/proc/ambarella/mmc_fixed_cd`, s čekáním, až zařízení
   zmizí a znovu se objeví. Vlastní skript firmwaru dělá totéž při zapnutí WiFi.
3. Ovladač se nahraje znovu, čímž se do čipu nahraje jeho firmware.
4. Když čip pořád neodpovídá, kroky 1–3 se opakují, nejvýš čtyřikrát.
5. K síti se připojí stejně jako při startu.

Proč existuje krok 4:

- Po obou skutečných pádech čip **nebyl po prvním novém nahrání firmwaru použitelný**. Ovladač ho
  našel a ohlásil `dhd_bus_start failed to sync with dongle`; hledání sítí končila vypršením času.
  Druhé nahrání fungovalo. Při prvním pádu proběhlo neúspěšné nahrání bez nového nalezení SDIO
  karty z kroku 2 a úspěšné s ním; při druhém pádu proběhla obě s ním. Samotné nové nalezení SDIO
  karty tedy není to, co čip oživí, a jestli je vůbec potřeba, nebylo odděleně zjištěno.
- Na zdravém čipu nové nahrání občas selže už při probe
  (`bcmsdh_sdmmc: probe of mmc0:0001:1 failed with error -110`) a další se povede. Čím se to
  řídí, se neví. Se zveřejněnou smyčkou v obou simulovaných zkouškách první nové nahrání selhalo
  a druhé se povedlo. S verzí před ní se v obou povedlo hned první. Verze, která čip vždycky
  resetovala dvakrát, měla pokaždé první nahrání úspěšné a druhé neúspěšné a WiFi už nikdy
  neobnovila. Proto se smyčka po každém nahrání čipu zeptá, místo aby něco předpokládala, a proto
  se čip, který odpovídá, znovu neresetuje.

Výsledky:

| Verze skriptu | Událost | Výpadek |
|---|---|---|
| Jen nové nahrání ovladače, potom (při dalším pokusu) nové nahrání s novým nalezením SDIO karty | Skutečný pád v 1652 s | 254 s |
| Jeden reset s novým nalezením SDIO karty na pokus, potom úplné připojení (byly potřeba dva pokusy) | Skutečný pád v 6294 s | 174 s |
| Stejná | Simulovaný pád, dvakrát | 29 s, 11 s |
| Vždy dva resety | Simulovaný pád | Nikdy se neobnovila (viz výše) |
| **Zveřejněná: reset, dokud čip neodpoví** | Simulovaný pád, dvakrát | 20 s, 30 s |
| **Zveřejněná** | Skutečný pád | Zatím nepozorován |

Pád se simuluje příkazem `touch /tmp/ipcam.test_dead` v kameře
([`tools/ipcam/simtest.py`](../tools/ipcam/)). Čip je při tom testu zdravý, takže test o skutečném
pádu říká málo. Kdyby si s ním zveřejněná smyčka neporadila, vrátí se k tomu, co dělala první
verze: když se připojení nepodaří, další pokus čip resetuje znovu.

## Kanály DFS

5GHz síť routeru byla na kanálu 60 (šířka 80 MHz), což je kanál DFS. Při jednom běhu router sám
přešel na kanál 56; kamera byla 83 s mimo síť a potom se znovu připojila bez pomoci skriptu.
Router, který musí kvůli radaru opustit kanál, to udělá každému klientovi. Pokud ti to router
dovolí, nastav 5GHz síť napevno na kanál od 36 do 48. Jestli to pomáhá i proti pádům čipu, se
nezkoušelo.

## Měření

Jedna kamera, napájená z USB portu počítače bez baterie, jeden domácí router.

| | 2,4 GHz, kanál 13 | 5 GHz, kanál 60 / 56 (80 MHz) |
|---|---|---|
| Signál / šum u kamery | −61 dBm / −78 dBm | −66 dBm / −82 dBm |
| Rychlost spoje (`wl rate`) | 5,5 Mb/s | 175–390 Mb/s |
| RTSP přes TCP, 20 s | 64–87 snímků (3–6 za vteřinu) | 580 snímků (30 za vteřinu) |
| RTSP přes UDP, 20 s | 581 snímků, 12 paketů ztraceno | 607 snímků, žádný ztracený |

Na 2,4 GHz ukázala počítadla ovladače 25 589 opakovaných vysílání na 8 353 odeslaných rámců
a 634 094 falešných detekcí nosné za zhruba deset minut: pásmo bylo u kamery silně rušené.
Jestli za to mohlo okolí, kanál 13 na okraji pásma, nebo rušení z USB kabelu, nebylo od sebe
odděleno. Na 5GHz síti téhož routeru běžel přenos s plnou snímkovou frekvencí.

**Úsporný režim WiFi.** Ovladač startuje s `wl PM` = 2. Odezvy pingu pak byly 1,2–1,5 s, občas
několik vteřin, a jednotlivé pingy se ztrácely. S `wl PM 0` byly 10–65 ms. Poté, co se kamera
znovu přidružila k přístupovému bodu, byla hodnota zase 2, takže ji skript nastavuje znovu.

**Přepnutí sítě bez restartu** (přes telnet, pro zkoušky):

```sh
wpa_cli -i wlan0 set_network 0 ssid '"other network"'
wpa_cli -i wlan0 reassociate
```

## Diagnostika

S `DIAG=yes` v `ipcam.conf` nechá skript telnet i webový server běžet a na kartu zapisuje:

| Soubor | Obsah |
|---|---|
| `ipcam.log`, `ipcam.old.log` | Co skript dělal při tomto běhu a při předchozím. Řádky začínající `==` jsou jeho vlastní; zbytek je výstup skriptů firmwaru |
| `ipcam_mon.log` | Každých 15 s: doba běhu, `wl PM`, signál, rychlost spoje, jestli má rozhraní adresu, a tři slova automatického vypnutí |
| `ipcam_dmesg.log` | Výpis linuxového jádra, připisovaný každých 15 s. Po pádu obsahuje výpis pádu čipu |
| `ipcam_rtos.bin`, `ipcam_rtos.txt` | Buffer výpisu RTOS, uložený pokaždé, když do něj RTOS zapíše ([sd-card-scripting.cs.md](sd-card-scripting.cs.md#reaching-rtos-memory-from-linux)) |

Soubory jdou číst z běžící kamery příkazem `curl http://<address>/DCIM/ipcam.log`; tak se pády
sledovaly, aniž by se sahalo na kartu. Výpis jádra obsahuje názvy a hardwarové adresy sítí ve tvém
okolí; než ho budeš sdílet, přečti si ho.

Nástroje pro práci po síti jsou v [`tools/ipcam/`](../tools/ipcam/): spouštění příkazů přes
telnet, hledání kamery, její sledování, čekání na obnovu, výměna skriptu na kartě běžící kamery.

Co stálo čas:

- Soubor se záznamem, zapisovaný přes přesměrování, které zůstává otevřené po celý běh, byl po
  odpojení napájení prázdný (0 bajtů). Skript proto připisuje po částech.
- `autoexec.ash` se nedá z Linuxu nahradit, dokud kamera běží („File exists“). `ipcam.sh` ano.
- Rozhraní si nechá starou adresu i poté, co čip zmizel. Skript adresu před připojením maže,
  jinak by „má adresu“ platilo okamžitě.
- Jednotlivé ztracené pingy (úsporný režim) nejsou výpadek. Nástroje počítají výpadek až od dvou
  ztrát.
- Hlášení „kamera je vypnutá“ jen podle přenosu bylo nejednou špatně. Dotkni se displeje.

## Doporučení

- Použij 5GHz síť, pokud ji router má a signál ke kameře dosáhne, pokud možno na pevném kanálu od
  36 do 48. 2,4GHz síť dej do `ESSID2` jako záložní.
- Když se obraz přes TCP zadrhává, zkus UDP (`ffmpeg -rtsp_transport udp`), a naopak.
- Dej kameře v routeru pevnou adresu.
- Program, který přenos čte, nastav tak, aby se sám připojoval znovu. Je třeba počítat s výpadky
  od půl minuty do několika minut.
- Baterii nech venku, pokud nechceš, aby se pořád nabíjela. Kamera běží jen z napájení přes USB.

<a id="security"></a>
## Zabezpečení

- **Telnet:** root, bez hesla. `TELNET=no` ho zastaví, jakmile WiFi běží.
- **Webový server:** `http://<address>/DCIM/` ukazuje celou kartu, **včetně `ipcam.conf` s heslem
  k WiFi**. Skript webový server zastaví, pokud v `ipcam.conf` není `WEB=yes` nebo `DIAG=yes`.
- **`DIAG=yes` nechá běžet obojí.** Používej ho k ladění v síti, které věříš, a potom ho odstraň.
- **RTSP:** bez ověřování. Nech kameru v důvěryhodné síti a nepřesměrovávej její porty.
- Na kartě je heslo k WiFi v čitelné podobě.
- Firmware také spouští démony vzdáleného API od Ambarelly. Ty se nezkoumaly.

## Poznámky k firmwaru: řízení WiFi

Nalezeno při sledování domněnky, že WiFi vypíná RTOS; skript z toho nic nepoužívá.

| Adresa / položka | Co |
|---|---|
| `0x422300` / `0x422394` | `AmpNetCtrl_WifiStop` / `AmpNetCtrl_WifiStart` |
| `0x8a6bc` | Zastavení WiFi v aplikaci; obsluha 205, zpráva `0xF0FF013C` |
| `0xF0FF013D` | Zpráva pro obsluhu 206 |
| `0x3ba54` | Tik WiFi; předvolba 182 je „WiFi zapnuto/vypnuto“; požadovaný stav v `[0x4254548]`, aktuální stav v `[0x425454c]` |
| `wifi_stop.sh fast` | Co RTOS spouští na linuxové straně, aby WiFi zastavil |

## Otevřené body

- [ ] Zveřejněná smyčka obnovy při skutečném pádu čipu.
- [ ] Příčina pádů čipu. Další pokusy: kanál bez DFS, `wl PM 2`, jen 2,4 GHz, chlazení.
- [ ] Jestli hraje roli nastavení WiFi ve vlastním menu kamery (při všech zkouškách vypnuté).
- [ ] Běh trvající den nebo déle a chování po restartu routeru.
- [ ] Teplo a odběr při napájení z USB bez baterie. Kamera je po hodině na dotek teplá a pořád se
      dá držet v ruce.
- [ ] Nastavení přenosu (rozlišení, datový tok) a jméno přenosu `liveMain`.
- [ ] Ověřování pro RTSP.
