# Řešení potíží a časté otázky

English: [troubleshooting.md](troubleshooting.md)

## Obecně

**Týká se to mojí kamery?**
Jen pokud je to SJ10 Pro Dual Screen z rodiny „Dual“ (WiFi Broadcom, 256MB NAND) a, u všeho, co
obsahuje adresy, má firmware V0.2.5 (2023.04.21). Viz [hardware.cs.md](hardware.cs.md).
Na kameře CT/RTL ani na obyčejné SJ10 Pro se nezkoušelo nic.

**Můžu tím z funkční kamery udělat nefunkční?**
Se skripty na SD kartu, jak jsou zveřejněné: zapisují jen do RAM a na kartu. S nástroji pro USB
režim boot ROM: čtení je neškodné; zápis do registrů, spouštění kódu a především tlačítko nahrávání
v AmbaUSB ne. Nahrávání nejdřív smaže celou flash.

**Musím kameru otevírat nebo pájet?**
Ne. Všechno se dělalo přes USB port, SD kartu a dva kontakty v prostoru pro baterii.

**Baterie mojí kamery je mrtvá. Vadí to?**
Pro nic z tohohle ne. Obě kamery běžely na napájení z USB s vyndanou baterií.

**Jaké počítače a systémy se použily?**
Jeden Mac (Apple Silicon, macOS). Shellové skripty používají `ioreg`, `say`, `diskutil`; nástroje
v C potřebují libusb a měly by jít přeložit i jinde, což se nezkoušelo.

## USB režim boot ROM

**Kamera se neobjeví jako `4255:0010`.**
Kontakty musí být zkratované ve chvíli, kdy přijde napájení z USB, baterie musí být venku a sponka
se nesmí dotýkat kovové destičky nad kontakty. Spusť `tools/macos/usb-monitor.sh`, ať vidíš, co se
objeví. Když se kamera ohlásí jako `070a:4026`, nastartovala normálně: zkrat nebyl na místě.

**ROM odpověděla na pár požadavků a pak každé čtení skončí vypršením času.**
Na zařízení sáhl jiný program. Zavři všechno, co se dívá na USB zařízení (v tomhle projektu:
Wattson, Helium, adb; a taky AmbaUSB, pokud používáš nástroje z příkazové řádky). Potom kameru odpoj
a vstup do režimu znovu. Nic jiného to nespraví.

**`run_cam.sh` skončí s „dram init“.**
Zkontroluj cestu k souboru `.ads` (`ADS=`). Tady použitý je `h22_lpddr3_456MHz.ads` z AmbaUSB
4.0.8. Jiné desky potřebují jiné nastavení DDR; žádné se nezkoušelo.

**`run_cam.sh` hlásí „no answer after stage ...“**
Stub se nevrátil, nebo se vrátil do ROM, která se zasekla. Odpoj, vstup do režimu znovu, zkus to
ještě jednou. Stub sedí jen na to jediné sestavení zavaděče, které přijme `patch_bld.py`.

**`amba_nandid` vypíše `NAND ID: 00 00 00 00 00`.**
Dělal to vždycky. Použij stupeň 1 stubu ([reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md#reading-the-nand-id-only)).

**Můžu těmihle nástroji nahrát jednotlivé oddíly?**
Ne, a je to záměr. Kopie zavaděče, kterou stub používá, má mazání a zápis vypnuté. Veškerý zápis
v tomhle projektu šel přes AmbaUSB.

## Nahrávání přes AmbaUSB

**AmbaUSB hlásí „Success“, ale kamera je pořád mrtvá.**
„Success“ se týká přenosu souboru. Hledej v záznamu řádky `Partition ...: Program OK` (potřebují
zapnutou volbu Verify a zvýšenou úroveň zpráv). Když tam všechny jsou a kamera pořád nestartuje,
podezírej nejdřív mapu načítání: [unbricking.cs.md](unbricking.cs.md#the-ploadinfo-pitfall).

**Jak poznám, jestli má můj servisní ELF opravenou mapu načítání?**
`build_elf.py` při úpravě vypíše `PloadInfo rewritten, 15 words`. Když na výsledek pustíš `--pload`
znovu, skončí s „none of the OLD values were found“. Po nahrání přečti zpět uživatelskou tabulku
oddílů a porovnej ji pomocí `pload.py diff`.

**Kamera po nahrání nestartuje a červená LED bliká jednou za vteřinu.**
Blikání velmi pravděpodobně pochází od nabíjecího čipu (chybí baterie) a o firmwaru nic neříká.
Zkontroluj místo toho z počítače, jestli se objeví USB zařízení.

**Po oživení kamera přišla o nastavení. Je pryč i kalibrace?**
Ano. Zapisovací program maže všechno. Kamera běží s výchozími hodnotami. O zkopírování kalibrace ze
zálohy jiného kusu se uvažovalo, ale nezkoušelo se.

**Můžu dárcovskou kameru vynechat a použít BST/BLD/PBA, které jsou v servisním ELF?**
Neví se. První pokus s neupraveným ELF „pseudo N“ nenastartoval a proč, se nezjistilo. Sestavení se
zaváděcími obrazy z balíčku, systémem V0.2.5 a opravenou mapou načítání se nikdy nezkoušelo. BST
z dárcovské kamery se od BST z balíčku liší v osmi slovech nastavení DDR.

**Co způsobilo nefunkčnost na samém začátku?**
Neví se. Kamera přestala startovat po aktualizaci z SD karty neurčeným souborem a první pokus se
servisním souborem pak přepsal to, co ze stop zbylo.

## Skripty na SD kartě

**Skript jako by nic nedělal.**
Zkontroluj název (`autoexec.ash`, v kořenovém adresáři) a pamatuj, že `sleep` počítá milisekundy.
Přidej na konec `savebin` výpisu RTOS a přečti si, co firmware říkal
([sd-card-scripting.cs.md](sd-card-scripting.cs.md#getting-the-rtos-log-without-a-serial-port)).

**Kamera se s mým skriptem na kartě zasekne při startu.**
Vyndej kartu. Tady to dělaly skripty, které hned po startu ukládaly velké oblasti paměti. Přesuň
ukládání na později.

**Dostanu výpis RTOS příkazem `dmesg rtos > c:\log.txt`?**
Ne. Výstup jde jen na UART. Ulož místo toho kruhový buffer z RAM.

## Webkamera

**Kamera se ohlásí jako webkamera, ale není vidět obraz.**
Aplikace si vybrala MJPEG, který tenhle firmware nabízí, ale neumí ho posílat. Použij zveřejněný
`autoexec.ash`, který MJPEG z deskriptoru odstraní. Pokud sis napsal vlastní skript, ověř nástrojem
`tools/webcam/uvc_desc`, že zbyl jen formát H.264.

**Jako webkamera se neobjeví vůbec.**
Po zapnutí počkej 20 s. Zkontroluj verzi firmwaru: skript je jen pro V0.2.5. Použij
`autoexec-diag.ash` a v dekódovaném výpisu hledej řádky `Received msg: 0xF0010399` a `[UVCD]`.

**Kam se poděla moje SD karta?**
V režimu webkamery kamera kartu počítači neukazuje. Použij čtečku karet.

**Po odstranění skriptu se kamera už neobjevuje jako úložné zařízení.**
Nastartuj jednou se souborem `back-to-storage.ash` přejmenovaným na `autoexec.ash`.

**4K?**
3840×2160 v jednom testu snímky dávalo a v jiném žádné. Použij 1080p.

**Windows nebo Linux?**
Nezkoušeno. Kamera nabízí UVC formát typu frame-based s GUID H264; jestli si s ním daný systém
poradí, záleží na jeho ovladači.

## IP kamera

Podrobnosti ke všemu, co tu je: [ip-camera.cs.md](ip-camera.cs.md).

**Kamera se po pár minutách sama vypne.**
Automatické vypnutí. Jeho nastavení v menu na kameře bez baterie nepřežije výpadek napájení.
Zveřejněné `autoexec.ash` a `ipcam.sh` časovač zadržují; zkontroluj, že jsou na kartě oba a že je
firmware V0.2.5 (na jiné verzi skript nechá časovač být).

**Přenos se zastavil a kamera na síti neodpovídá.**
Nejdřív se dotkni displeje. Když se objeví živý obraz, kamera běží a pryč je jen WiFi: nejspíš spadl
firmware WiFi čipu. Skript ho nahraje znovu; počkej pár minut. `ipcam.log` na kartě řekne, co se
stalo (`WiFi chip does not answer`, `WiFi recovery, attempt N`, `recovered`).

**Kamera se po takovém selhání už nevrátí.**
Vypni ji a zapni. Potom dej do `ipcam.conf` `DIAG=yes`, počkej na další selhání a přečti si
`ipcam.log` a `ipcam_dmesg.log`.

**Obraz se trhá, jen pár sn./s.**
Podívej se přes telnet na `wl rate` a `wl PM`. Rychlost spojení pár Mbit/s znamená zarušené pásmo;
použij síť 5 GHz. `wl PM` musí být 0.

**Odezvy pingu vteřinu a víc, ztracené pingy.**
Úsporný režim WiFi (`wl PM` = 2). Skript ho nastavuje na 0 a nastavení opakuje.

**Krátké výpadky kolem minuty na 5 GHz.**
Router změnil kanál (DFS). Nastav síť 5 GHz napevno na kanál od 36 do 48.

**`ipcam.log` je prázdný nebo chybí.**
Skript neběžel: zkontroluj tři názvy souborů na kartě a to, že `ipcam.conf` má unixové nebo dosové
konce řádků a žádné uvozovky kolem hodnot. Záznam předchozího běhu je `ipcam.old.log`.

**Nedostanu se na kameru telnetem ani prohlížečem.**
S `TELNET=no` a bez `WEB=yes` nebo `DIAG=yes` jsou oba záměrně vypnuté.

**Je moje heslo k WiFi na kameře v bezpečí?**
Je na kartě v čitelné podobě, a když běží webový server, kdokoli v síti si ho přečte na
`http://<address>/DCIM/ipcam.conf`. Nech webový server vypnutý.

## Čím se to nezabývá

- Aktualizace firmwaru z SD karty. Formát aktualizačního souboru a jeho kontrolního souboru je
  zdokumentovaný
  ([boot-chain-and-nand.cs.md](boot-chain-and-nand.cs.md#image-headers-and-the-update-file)), ale
  samotný průběh aktualizace se nezkoumal, a nepovedenou aktualizací z SD karty tenhle projekt
  začal.
- Sériová konzole (UART). Nikdy nebyla připojená.
