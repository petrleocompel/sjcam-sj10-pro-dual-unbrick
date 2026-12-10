# sj10pro-toolkit

Poznámky, skripty a nástroje z rozboru akční kamery **SJCAM SJ10 Pro Dual Screen** (Ambarella H22).
Vzešly z něj tři věci:

1. **Podařilo se oživit mrtvou kameru** přes servisní USB režim boot ROM, s nástrojem AmbaUSB od
   výrobce čipu a s přestavěným servisním souborem. Rozhodující nález: zapisovací program uvnitř
   servisního souboru ukládá do tabulky oddílů mapu načítání systému, kterou má pevně v sobě. Když
   mapa neodpovídá nahrávanému systému, kamera zůstane mrtvá, přestože se všechny oddíly ověří jako
   v pořádku.
2. **Kamera funguje jako USB webkamera** (1080p, H.264) se skriptem na SD kartě, bez rozebírání a bez
   zásahu do flash.

3. **Kamera funguje jako IP kamera přes WiFi** (RTSP, 720p), napájená z USB bez baterie, opět se
   skriptem na SD kartě. Skript drží na uzdě časovač automatického vypnutí a znovu nahraje WiFi čip,
   když mu spadne firmware, což se občas stává.

English version: [README.md](README.md). Každá stránka má vedle sebe český překlad (`*.cs.md`);
hlavní verze jsou ty anglické.

> ## ⚠️ Nejdřív tohle
>
> - **Kameru tím můžeš zničit.** Nahrávání přes AmbaUSB před zápisem smaže celou flash, včetně
>   kalibrace konkrétního kusu. Dělej to jen s kamerou, která už stejně nefunguje.
> - **Všechno tady platí pro firmware V0.2.5 (2023.04.21) na hardwarové variantě s 256MB NAND
>   Kioxia/Toshiba (ID `98 DA 90 15 76`).** Skripty obsahují přímé adresy v paměti. Na jiné verzi
>   firmwaru nebo na variantě CT/RTL zapisují na špatná místa.
> - **Každý výsledek pochází z jedné nebo dvou kamer.** „Ověřeno“ níže znamená „fungovalo na kusu,
>   který jsme měli“, nic víc.
> - Bez jakékoli záruky. Jednáš na vlastní riziko.

## Stav

| Téma | Stav | Podrobnosti |
|---|---|---|
| Vstup do USB režimu boot ROM, čtení paměti přes ROM | Ověřeno na dvou kusech | [docs/boot-rom-usb-mode.cs.md](docs/boot-rom-usb-mode.cs.md) |
| Přečtení prvních 2,5 MB flash přes USB (ID čipu NAND přes USB: jeden kus) | Ověřeno na dvou kusech | [docs/reading-nand-over-usb.cs.md](docs/reading-nand-over-usb.cs.md) |
| Stavba servisního ELF (opakovatelná, bajt po bajtu stejná jako nahraný soubor) | Ověřeno | [docs/building-the-service-elf.cs.md](docs/building-the-service-elf.cs.md) |
| Oživení přes AmbaUSB s přestavěným ELF | Ověřeno na jednom kusu | [docs/unbricking.cs.md](docs/unbricking.cs.md) |
| USB webkamera, 848×480, 1280×720 a 1920×1080 při 30 sn./s, počítač s macOS | Ověřeno na jednom kusu | [docs/usb-webcam.cs.md](docs/usb-webcam.cs.md) |
| USB webkamera v rozlišení 3840×2160 | Nespolehlivé (jednou šlo, jednou ne) | |
| USB webkamera s Windows nebo Linuxem | Nezkoušeno | |
| Záloha funkční kamery na SD kartu | Kopírovací skript je ověřený; zveřejněné časování startu ne | [sdcard/backup](sdcard/backup/) |
| Oživená kamera: WiFi, nahrávání, oba displeje, menu | V době psaní ještě neověřeno | |
| Přenos kalibrace z jiného kusu | Nezkoušeno | |
| Stupeň 5 stubu a oprava časovače pro stupeň 2 | Nezkoušeno | [tools/stub](tools/stub/) |
| IP kamera přes WiFi (RTSP), 5 GHz, 30 sn./s, napájení z USB bez baterie | Ověřeno na jednom kusu, běhy do 3,5 hodiny | [docs/ip-camera.cs.md](docs/ip-camera.cs.md) |
| Automatické vypnutí zadržené skriptem | Ověřeno na jednom kusu | [docs/ip-camera.cs.md](docs/ip-camera.cs.md#auto-power-off-without-a-battery) |
| Obnova po pádu firmwaru WiFi čipu | Dva skutečné pády přežité se starší podobou skriptu; zveřejněná podoba vyzkoušená jen na simulovaných pádech | [docs/ip-camera.cs.md](docs/ip-camera.cs.md#the-wifi-chips-firmware-crashes) |
| Příčina pádů WiFi čipu | Neznámá | |
| IP kamera v provozu den a déle | Nezkoušeno | |
| Jakákoli kamera CT/RTL, jakákoli jiná verze firmwaru | Nezkoušeno | [docs/hardware.cs.md](docs/hardware.cs.md) |
| Původní příčina nefunkčnosti | Neznámá | |

## Dokumentace

| Stránka | Obsah |
|---|---|
| [docs/hardware.cs.md](docs/hardware.cs.md) | Kamera, její čipy, jak se hlásí na USB, hardwarové varianty a jak je rozeznat |
| [docs/boot-chain-and-nand.cs.md](docs/boot-chain-and-nand.cs.md) | Stupně startu, rozložení NAND, tabulky oddílů, mapa načítání, formáty souborů firmwaru |
| [docs/boot-rom-usb-mode.cs.md](docs/boot-rom-usb-mode.cs.md) | Vstup do USB režimu, protokol ROM, na co si dát pozor |
| [docs/reading-nand-over-usb.cs.md](docs/reading-nand-over-usb.cs.md) | Stub, který pouští vlastní rutiny zavaděče kamery a čte jimi flash |
| [docs/building-the-service-elf.cs.md](docs/building-the-service-elf.cs.md) | `build_elf.py`: vstupy, příkaz, očekávaný výstup, kontroly |
| [docs/unbricking.cs.md](docs/unbricking.cs.md) | Oprava krok za krokem, včetně pasti s mapou načítání |
| [docs/sd-card-scripting.cs.md](docs/sd-card-scripting.cs.md) | `autoexec.ash`: příkazy, časování, přístup do Linuxu, jak dostat ven výpis RTOS |
| [docs/usb-webcam.cs.md](docs/usb-webcam.cs.md) | Režim webkamery a proč je potřeba každý řádek skriptu |
| [docs/firmware-analysis.cs.md](docs/firmware-analysis.cs.md) | Formáty obrazů, architektura, postup, tabulky adres |
| [docs/troubleshooting.cs.md](docs/troubleshooting.cs.md) | Řešení potíží a časté otázky |
| [docs/ip-camera.cs.md](docs/ip-camera.cs.md) | WiFi klient a RTSP: jak to funguje, automatické vypnutí, pády WiFi čipu a obnova, měření, zabezpečení |

## Co je kde

| Cesta | Obsah | Sahá na kameru? |
|---|---|---|
| [`sdcard/webcam/`](sdcard/webcam/) | Skript na SD kartu pro režim webkamery | Běží v kameře; mění jen RAM |
| [`sdcard/ip-camera/`](sdcard/ip-camera/) | Skripty na SD kartu pro IP kameru přes WiFi | Běží v kameře; mění jen RAM |
| [`sdcard/backup/`](sdcard/backup/), [`sdcard/device-info/`](sdcard/device-info/) | Skripty na SD kartu, které zkopírují oddíly flash a údaje o systému na kartu | Běží v kameře; jen čtou |
| [`tools/bootrom-usb/`](tools/bootrom-usb/) | Nástroje pro USB režim boot ROM (libusb) | Ano. Tři jen čtou, dva umějí zapisovat do registrů a spouštět kód |
| [`tools/stub/`](tools/stub/) | Stub, úprava zavaděče a skript pro čtení NAND přes USB | Ano. Čte flash, zapisuje do RAM |
| [`tools/service-elf/`](tools/service-elf/) | Stavba a kontrola servisního ELF, pomůcky pro soubory firmwaru | Ne (jen soubory) |
| [`tools/analysis/`](tools/analysis/) | Pomůcky pro disassembly a křížové odkazy, dekodér výpisu RTOS | Ne (jen soubory) |
| [`tools/webcam/`](tools/webcam/) | Generátor skriptu, výpis deskriptoru, test počtu snímků | Generátor ne. Testy jen čtou nebo otevřou obraz z kamery |
| [`tools/ipcam/`](tools/ipcam/) | Síťové pomůcky pro IP kameru: příkazy přes telnet, hledání a sledování kamery, výměna skriptu v běžící kameře | Ano, po síti; `push_script.sh` přepisuje soubor na kartě |
| [`tools/macos/`](tools/macos/) | Hlídače USB pro macOS | Ne (čtou jen registr zařízení) |

Každá složka má vlastní README (anglicky `README.md`, česky `README.cs.md`) s příkazy pro překlad a
popisem jednotlivých souborů.

## Rychlý start: webkamera

1. Ověř, že kamera má firmware V0.2.5 (2023.04.21).
2. Zkopíruj [`sdcard/webcam/autoexec.ash`](sdcard/webcam/autoexec.ash) do kořene microSD karty.
3. Vlož kartu, připoj kameru k počítači, zapni ji a počkej asi 20 vteřin.
4. V aplikaci vyber kameru „Amba Video Class H264“.

Zpět se dostaneš smazáním souboru z karty (ve čtečce; v režimu webkamery kamera kartu počítači
neukazuje).

## Rychlý start: IP kamera

1. Ověř, že kamera má firmware V0.2.5 (2023.04.21).
2. Zkopíruj `autoexec.ash` a `ipcam.sh` ze složky [`sdcard/ip-camera/`](sdcard/ip-camera/) do kořene
   microSD karty a `ipcam.conf.example` jako `ipcam.conf` s názvem a heslem tvé sítě.
3. Vlož kartu, připoj napájení přes USB, zapni kameru a počkej půl minuty.
4. Otevři `rtsp://<adresa kamery>/live`.

Nejdřív si přečti [poznámky k zabezpečení](docs/ip-camera.cs.md#security): firmware má telnet
s přihlášením roota bez hesla, webový server, který ukazuje SD kartu, a obraz bez hesla.

## Bezpečnostní pravidla

Platila po celou dobu projektu a jsou zopakovaná u každého nástroje, kterého se týkají.

- Funkční kamera je **jen ke čtení**: žádné nahrávání přes AmbaUSB, žádné příkazy `t drv nand ...`.
- Když je funkční kamera připojená v USB režimu boot ROM, na tlačítko nahrávání v AmbaUSB nesahej.
- Nahrávej jen do nefunkčního kusu, a jen jako vědomý krok.
- Rutiny zavaděče pro mazání a zápis ze stubu nikdy nevolej.
- Nedávej na SD kartu skripty, které hned při startu ukládají velké bloky paměti; funkční kameru
  zasekly.
- Před prací s USB režimem boot ROM zavři všechny ostatní programy, které sahají na USB zařízení.

## Co v repozitáři není

Žádný firmware výrobce, žádné servisní ELF soubory, žádné AmbaUSB, žádné výpisy z kamer, žádné výpisy
disassembly. Dokumentace říká, co je který potřebný soubor, kde ho majitel kamery získá a jak ověří,
že má ten správný (velikosti, hodnoty CRC-32 a SHA-256). Soubor `.gitignore` je nastavený tak, aby se
takové soubory do repozitáře nedostaly; pracovní soubory si drž ve složce `./work/`, kterou git
ignoruje.

Co nástroje potřebují: Python 3, clang, libusb (`brew install libusb`) a pro samotné nahrávání AmbaUSB
od Ambarelly (použitá verze 4.0.8). Všechno vzniklo a běželo na macOS.

## Licence

Původní skripty, nástroje a dokumentace v tomto repozitáři jsou nabídnuté pod
[licencí MIT](LICENSE).

*Poznámka pro majitele repozitáře: MIT je návrh z doby, kdy se repozitář sestavoval. Licenci i řádek
s autorstvím v souboru `LICENSE` si před zveřejněním uprav podle sebe a tuhle poznámku pak smaž.*

Licence se týká jen toho, co v repozitáři je. Firmware SJCAM, nástroje Ambarelly ani data přečtená
z kamery tu nejsou a licence se na ně nevztahuje; platí pro ně podmínky jejich vlastníků.

Projekt nemá nic společného s firmami SJCAM ani Ambarella.
