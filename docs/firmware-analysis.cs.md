# Poznámky k rozboru firmwaru

English: [firmware-analysis.md](firmware-analysis.md)

Jak se obrazy firmwaru rozebíraly a které adresy se našly. Pomocné skripty jsou v
[tools/analysis](../tools/analysis/). V repozitáři není žádný firmware ani dlouhé výpisy; pracuješ
s vlastní kopií souborů výrobce.

Všechny adresy na této stránce platí pro firmware **V0.2.5 (2023.04.21)** modelu Dual Screen.

## Obrazy

Rozděl aktualizační soubor výrobce:

```sh
python3 tools/service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/
```

| Obraz | Co to je | Architektura | Adresa načtení |
|---|---|---|---|
| `sys.bin` | RTOS a celá aplikace kamery | ARM32 (instrukce A32) | `0x20000` |
| `dsp.bin` | Kód DSP | – | – |
| `rom.bin` | Data pro stranu RTOS; nahrává se do oddílu SYS_DATA. Nezkoumáno | – | – |
| `lnx.bin` | Linuxové jádro 4.9.0 | AArch64 | `0x3a680000` |
| `rfs.bin` | Kořenový souborový systém Linuxu, squashfs 4.0 s kompresí LZO | – | – |
| zavaděč (`bld.bin`, z výpisu NAND) | Zavaděč Ambarella | AArch64 | `0x10000000` |
| boot ROM (vyčtená přes USB) | – | AArch64 | `0xffff0000` |

Jádra jsou 64bitová a zavaděč, ATF i Linux je tak používají. Obraz RTOS je přesto 32bitový kód ARM.
Když disassembly souboru `sys.bin` vypadá jako šum, je zvolená špatná architektura.

`sys.bin` je tělo obrazu bez 256bajtové hlavičky, takže offset v souboru = adresa − `0x20000`.

Kořenový souborový systém se rozbalí běžnými nástroji pro squashfs. Je postavený na BusyBoxu
a obsahuje mimo jiné `AmbaRTSPServer`.

## Pracovní postup

Skripty jsou záměrně primitivní: žádné projektové soubory, žádná databáze, jen „ukaž mi tenhle
rozsah“ a „kdo na tohle odkazuje“. Potřebují jen Python a clang/objdump, které jsou součástí
nástrojů příkazové řádky od Applu.

1. **Začni od řetězce.** Hlášky do výpisu a názvy příkazů jsou v obrazu jako prostý text.

   ```sh
   strings -t x fw/sys.bin | grep -i uvc
   python3 tools/analysis/xref32.py fw/sys.bin 0x20000 "rec_connected_cam_usb_connect"
   ```

   `xref32.py` ohlásí každé místo, které adresu řetězce skládá dvojicí `movw`/`movt` nebo ji má
   uloženou jako literál:

   ```
   {'0x4d2ef0': 'rec_connected_cam_usb_connect'}
   movw  @0x38590 -> 0x4d2ef0 'rec_connected_cam_usb_connect'
   ```

   Řetězec zadaný jako argument se musí shodovat od prvního znaku řetězce v obrazu, jinak nalezená
   adresa leží uprostřed něj a nic na ni neodkazuje.

2. **Disassembluj okolí nálezu.**

   ```sh
   tools/analysis/dis32.sh fw/sys.bin 0x20000 0x38514 0x38700 > f74.txt
   ```

3. **Doplň poznámky.** `strs.py` vyhodnotí dvojice adres ve výpisu a ukáže řetězce, které za nimi
   jsou, z čehož se obvykle pozná, čím se funkce zabývá:

   ```sh
   python3 tools/analysis/strs.py fw/sys.bin f74.txt
   ```

   Pro začátek rutiny kodéru UVC to vypíše například:

   ```
   dc760 0x50bc6c '[UVCD] Host wants to Start encode!'
   dc7a8 0x50bd08 '[UVCD] H264 Format. '
   ```

4. **Sleduj data.** `xref32.py` bere i adresy: `xref32.py fw/sys.bin 0x20000 69f3fc` vypíše kód,
   který sahá na slovo s příznaky aplikace. `blxref.py` vypíše, kdo funkci volá, a `constxref.py`
   najde, kde se skládá konstanta, například číslo zprávy:

   ```sh
   python3 tools/analysis/blxref.py fw/sys.bin 0x20000 89cd0       # who resets the idle counter?
   python3 tools/analysis/constxref.py fw/sys.bin 0x20000 E0010011 # who posts the power-off message?
   ```

5. **Potvrď na kameře.** Přečti nebo změň slovo příkazy `readl`/`writel` ze skriptu na SD kartě
   a ulož výpis RTOS, ať vidíš, co firmware řekl
   ([sd-card-scripting.cs.md](sd-card-scripting.cs.md)). Na kameře, která je v síti, jde totéž
   naživo ze strany Linuxu pomocí `devmem`
   ([sd-card-scripting.cs.md](sd-card-scripting.cs.md#reaching-rtos-memory-from-linux)).

Pro kód AArch64 (zavaděč) dělá stejnou práci `xref.py` s dvojicemi ADRP/ADD. Samotný zavaděč se
disassembloval celý pomocí clang a objdump stejným způsobem, jakým to `dis32.sh` dělá pro rozsah;
`dis.py` vytiskne rozsah takového výpisu ve dvou sloupcích.

## Adresy v obrazu `sys` (V0.2.5)

| Adresa | Co |
|---|---|
| `0x82130` | Stavový automat, který zpracovává připojení USB |
| `0x38514` | Obsluha zprávy 74, `rec_connected_cam_usb_connect` |
| `0xdcda8` | Spuštění třídy UVC |
| `0xdc750` | `AppUvcd_EncodeStart`; pro formát MJPEG vypíše „Not support for MJPEG!“ |
| `0x69f3fc` | GFlags aplikace kamery; obsluha 74 vyžaduje `(GFlags & 0x14) == 4` |
| `[[0x4051c68] + 0x7b]` | Nastavení „USB režim“ (0 úložiště, 2 jen nabíjení, 3 UVC, 4 „simple“) |
| `0x158b968` | Tabulka deskriptorů UVC pro high-speed (`0x25c` bajtů) |
| `0x158be88` | Délka této tabulky |
| `0x4011c4c` | Kruhový buffer výpisu RTOS (`0x40000` bajtů) |
| `0x18dffa0` | Struktura, která drží pozici zápisu do výpisu na offsetu `0x5e0` (slovo na `0x18e0580`) |
| `0x89b5c` | Automatické vypnutí: obsluha časovače, jednou za vteřinu. Slova kódu používaná ke kontrole firmwaru: `0x89b68` = `0xE3500002`, `0x89b6c` = `0x089DA818` |
| `0x42544b0` | Stav automatického vypnutí: `+4` časovač zaregistrován, `+8` režim (1 = 180 s, 2 = 300 s, 3 = 600 s, jiné = `0xffff` s), `+0xc` vteřiny nečinnosti |
| `0x89c30`, `0x89cd0` | Automatické vypnutí: nastavení režimu (0 časovač odregistruje), vynulování počítadla |
| `0x34444` | Kontrola aktivity, kterou volá obsluha automatického vypnutí |
| `0x422300`, `0x422394` | `AmpNetCtrl_WifiStop`, `AmpNetCtrl_WifiStart` |
| `0x8a6bc` | Zastavení WiFi v aplikaci (obsluha 205) |
| `0x3ba54` | Tik WiFi; preference 182 = WiFi zapnuto/vypnuto; požadovaný stav `[0x4254548]`, aktuální stav `[0x425454c]` |

Zprávy aplikace kamery:

| Zpráva | Význam |
|---|---|
| `0xF00103C8` | Posílá se po detekci nabíječky; vede k obsluze 222 |
| `0xF0010399` | „USB připojeno“; obsluha 74 |
| `0xF0FF0138` | Zastavení živého náhledu („VfStop“); obsluha 92 |
| `0xF0FF013C` | Zastavení WiFi; obsluha 205 |
| `0xF0FF013D` | Obsluha 206 (WiFi; dál nezkoumáno) |
| `0xE0010011` | Vypnutí; posílá ji časovač automatického vypnutí, zpracovává se poblíž `0x85f4c` |

Položky k automatickému vypnutí a k WiFi vysvětluje [ip-camera.cs.md](ip-camera.cs.md).

## Adresy v zavaděči (V0.2.5, báze 0x10000000)

Viz tabulku v
[reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md#bootloader-routines-the-stub-calls).
Délka zavaděče `0x25338`, CRC-32 `a3b3b543`.

## Řetězce, podle kterých se pozná hardwarová varianta

| Firmware | WiFi | Panel |
|---|---|---|
| V0.2.5 (`Dual`) | `bcmdhd` | `ZH013X2555A`, `SJCAM9806E` |
| V0.3.1CT (`RTL`) | `8821cs` | `wdf9648w` |

Název nabíjecího čipu `SGM41511` se jako řetězec vyskytuje také.

## Co se smí zveřejnit

Adresy, offsety, čísla zpráv, krátké úryvky a vlastní nástroje: ano. Obrazy výrobce, výpisy z kamery
a dlouhé výpisy disassembly: ne. `.gitignore` v tomto repozitáři je podle toho nastavený.
