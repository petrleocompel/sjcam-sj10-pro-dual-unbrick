# IP kamera přes WiFi (RTSP)

English: [README.md](README.md)

Při každém startu připojí kameru k tvé WiFi síti jako klienta. Vlastní RTSP server firmwaru pak
poskytuje živý obraz na `rtsp://<camera address>/live`. Skript také kameře nedovolí, aby se sama
vypnula, a obnoví WiFi, když firmware WiFi čipu spadne.

Pozadí, měření a otevřené problémy: [docs/ip-camera.cs.md](../../docs/ip-camera.cs.md).

**Jen pro firmware V0.2.5 (2023.04.21).**

## Použití

1. Zkopíruj `autoexec.ash` a `ipcam.sh` do kořene microSD karty s FAT32.
2. Zkopíruj na kartu `ipcam.conf.example` jako `ipcam.conf` a vyplň svou síť:

   ```
   ESSID=name of the network
   PASSWORD=its password
   TELNET=no
   ```

   Pokud má tvůj router 5GHz síť, použij ji a 2,4GHz síť dej do `ESSID2`
   (proč, to je na stránce dokumentace).
3. Vlož kartu, připoj napájení z USB a kameru zapni. Baterie není potřeba. Asi do půl minuty je
   kamera v síti. Její adresu najdi v seznamu klientů svého routeru a nastav jí tam pevnou adresu.
4. Otevři `rtsp://<address>/live` ve VLC, ve ffmpeg nebo v rekordéru. Obraz je 1280×720 H.264,
   asi 30 sn./s.

Nastavení automatického vypnutí v menu měnit nemusíš; skript se o něj postará.

Návrat zpět: smaž ty tři soubory z karty.

## ipcam.conf

| Řádek | Význam |
|---|---|
| `ESSID=` | Název sítě. Mezery nevadí, bez uvozovek |
| `PASSWORD=` | Její heslo |
| `ESSID2=` | Nepovinná záložní síť se stejným heslem; zkusí se, když se k první nedá připojit |
| `TELNET=no` | Zastaví telnet server, jakmile WiFi běží |
| `WEB=yes` | Nechá běžet webový server kamery. **Ten ukazuje celou kartu, včetně tohoto souboru**, na `http://<address>/DCIM/`. Bez tohoto řádku ho skript zastaví |
| `DIAG=yes` | Diagnostika: zapisuje záznamy na kartu (níže) a **nechá běžet telnet i webový server**, ať řádky výše říkají cokoli |

## Co které soubory dělají

| Soubor | Kde běží | Účel |
|---|---|---|
| `autoexec.ash` | RTOS | Nastaví USB režim na UVC, aby počítač na USB kabelu nepřepnul kameru do režimu čtečky karet (což zastaví přenos); počká 12 s na Linux; nastaví slovo s režimem automatického vypnutí na 0; spustí `ipcam.sh` |
| `ipcam.sh` | Linux | Sestaví v `/tmp` konfiguraci WiFi z výchozí konfigurace firmwaru a tvého `ipcam.conf` a spustí na ní vlastní `wifi_start.sh` z firmwaru; vypne úsporný režim WiFi; každých 20 s vynuluje počítadlo nečinnosti v RTOS; hlídá WiFi čip a po pádu ho znovu spustí |
| `ipcam.conf` | – | Název tvé sítě a heslo. Nikdy ho necommituj; `.gitignore` ho vylučuje |

Do flash kamery se nic nezapisuje. Název a heslo WiFi existují jen na kartě.

## Soubory, které skript zapisuje na kartu

| Soubor | Kdy | Obsah |
|---|---|---|
| `ipcam.log` | Vždy | Co se stalo od posledního startu; heslo je odfiltrované. Řádky začínající `==` pocházejí přímo z `ipcam.sh` |
| `ipcam.old.log` | Vždy | Totéž pro předchozí běh |
| `ipcam_mon.log`, `ipcam_dmesg.log`, `ipcam_rtos.bin`, `ipcam_rtos.txt` | `DIAG=yes` | Stav WiFi každých 15 s, výpis linuxového jádra, buffer výpisu RTOS. Rostou; občas je smaž. Obsahují názvy a hardwarové adresy sítí ve tvém okolí |

## Zabezpečení

- Firmware spouští **telnet server s přihlášením roota bez hesla**. `TELNET=no` ho zastaví, jakmile
  WiFi běží.
- Firmware spouští **webový server, který ukazuje SD kartu**, a s ní i `ipcam.conf` a tvoje heslo
  k WiFi. Skript ho zastaví, pokud si neřekneš o něco jiného.
- `DIAG=yes` obě ochrany vypíná. Až skončíš s laděním, řádek odstraň.
- RTSP přenos **nemá heslo**. Dívat se může kdokoli ve stejné síti. Nevystavuj kameru do
  internetu.
- Na kartě je tvoje heslo k WiFi v čitelné podobě.

## Stav

Ověřeno na jedné kameře (firmware V0.2.5, klient na macOS, ffmpeg): připojení, přenos na 5 GHz při
30 sn./s, 3,5 hodiny, aniž by se kamera vypnula, obnova WiFi po dvou skutečných pádech firmwaru
čipu (výpadky asi 4 a 3 minuty) se starší podobou kódu obnovy.

Neověřeno:

- Smyčka obnovy ve zveřejněné podobě zatím viděla jen simulované pády (výpadky 20 s a 30 s).
  Skutečný pád se pod ní ještě nestal.
- `ipcam.sh` tady je skript, který běžel v kameře, s hlášeními a názvy funkcí přeloženými do
  angličtiny. Samotný přeložený soubor prošel jen kontrolou syntaxe.
- Běhy delší než pár hodin.
