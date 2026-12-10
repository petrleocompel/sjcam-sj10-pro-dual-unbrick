# Startovací řetězec a rozložení NAND

English: [boot-chain-and-nand.md](boot-chain-and-nand.md)

Platí pro firmware V0.2.5 na variantě s 256MB NAND. Hodnoty označené „pozorováno“ byly přečtené
z jedné funkční kamery; názvy polí, která výrobce nedokumentuje, jsou náš výklad dat.

## Startovací řetězec

| Stupeň | Kde je uložen | Kam se načítá | Poznámky |
|---|---|---|---|
| Boot ROM | V SoC, mapovaná na `0xffff0000` | – | Přečte strapovací piny. Startuje z NAND, nebo přejde do USB režimu, když jsou při zapnutí zkratované servisní kontakty |
| BST (bootstrap) | Blok 0 NAND, stránky 0–1 (4096 bajtů) | – | Rozběhne hodiny a DRAM. Obsahuje nastavení DDR, které se mezi hardwarovými provedeními liší |
| BLD (zavaděč) | Bloky 2–3 NAND | `0x10000000` | AArch64. Přečte obě tabulky oddílů, načte ATF a systém |
| ATF (ARM Trusted Firmware) | Bloky 12–19 NAND | `0x4000` | Zavaděč před skokem do něj vypíše „Enter ATF“ |
| SYS (systém RTOS) | od bloku 20 NAND | `0x20000` | Kód ARM32. Z flash se do RAM kopíruje podle **mapy načítání** v uživatelské tabulce oddílů |
| Jádro Linuxu a kořenový souborový systém | vlastní oddíly | jádro na `0x3a680000` | Běží vedle RTOS; kořen je squashfs na `mtdblock5`. Jak a kdy se spouští, se nezkoumalo |
| PBA (aktualizátor firmwaru) | Bloky 4–11 NAND | `0x20000` | Spustí se místo systému, když si o to řekne `BldMagicCode` v uživatelské tabulce oddílů |

`BldMagicCode` je slovo na offsetu `0x08` uživatelské tabulky oddílů. Na obou kamerách mělo hodnotu
`0xffffffff` (běžný start), takže důvodem, proč nefunkční kamera zůstávala mrtvá, nebyl zaseknutý
„aktualizační režim“.

<a id="nand-layout"></a>
## Rozložení NAND

Mazací bloky mají 128 KiB (`0x20000`), stránky 2048 bajtů.

| Bloky | Offset | Obsah | Linux MTD |
|---|---|---|---|
| 0 | `0x000000` | BST ve stránkách 0–1, systémová tabulka oddílů ve stránce 2 (`0x1000`) | – |
| 1 | `0x020000` | Uživatelská tabulka oddílů | `mtd0` VENDOR_DATA |
| 2–3 | `0x040000` | BLD | – |
| 4–11 | `0x080000` | PBA | – |
| 12–19 | `0x180000` | ATF | – |
| od 20 | `0x280000` | SYS_SW, `0x2a00000` | `mtd1` |
| | `0x2c80000` | DSP_uCode, `0x600000` | `mtd2` |
| | `0x3280000` | SYS_DATA (obraz `rom`), `0x3000000` | `mtd3` |
| | `0x6280000` | LINUX_Kernel, `0xa00000` | `mtd4` |
| | `0x6c80000` | LINUX_RFS, `0x3c00000` | `mtd5` |
| | `0xa880000` | LINUX_HIBER_IMG, `0x3040000` | `mtd6` |
| | `0xd8c0000` | VIDEO_REC_IDX, `0xd80000` | `mtd7` |
| | `0xe640000` | CALIB, `0x280000` | `mtd8` |
| | `0xe8c0000` | USER_SETTING, `0x1c0000` | `mtd9` |
| | `0xea80000` | DRIVE_A, `0x680000` | `mtd10` |
| | `0xf100000` | DRIVE_B, `0x680000` | `mtd11` |

Seznam MTD je z výpisu jádra funkční kamery. Tabulka vadných bloků leží na konci čipu (jádro ji najde
na stránkách 131008 a 130944).

Prvních 20 bloků není z Linuxu vidět. Dají se přečíst v USB režimu boot ROM
([reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md)).

Na funkční kameře obsahoval oddíl CALIB tři stránky dat a USER_SETTING jednu stránku.

## Systémová tabulka oddílů (blok 0, offset 0x1000)

Položky pozorované na funkční kameře:

| Název | První blok | Bloků | Adresa načtení | Délka | CRC-32 |
|---|---|---|---|---|---|
| BOOTSTRAP | 0 | 1 | – | `0x1000` | `aa01fad4` |
| BOOTLOADER | 2 | 2 | `0x10000000` | `0x25338` | `a3b3b543` |
| FW_UPDATER | 4 | 8 | `0x20000` | `0x53f40` | `754477b4` |
| ARM_TRUST_FW | 12 | 8 | `0x4000` | `0x5020` | `5057c121` |
| HYPERVISOR | 20 | – | – | – | – |

CRC je obyčejné CRC-32 těla obrazu. `tools/service-elf/bootarea_split.py` tuhle tabulku přečte,
vyřízne obrazy z výpisu a zkontroluje je; to, že všechna čtyři CRC sedí, je dokladem, že rozložení
položky známe pro tento účel dost dobře.

## Uživatelská tabulka oddílů (blok 1)

2048 bajtů. Co je známo:

| Offset | Obsah |
|---|---|
| `0x04` | Magická hodnota `0x8732dfe6` (stejná jako v hlavičce aktualizačního souboru pro SD kartu) |
| `0x08` | `BldMagicCode`; `0xffffffff` = spustit systém |
| od `0x14` | Názvy a geometrie oddílů (VENDOR_DATA, SYS_SW, DSP_uCode, SYS_DATA, …) |
| `0x454` | **PloadInfo**, mapa načítání systému: 30 slov, `0x78` bajtů |

<a id="the-load-map-ploadinfo"></a>
## Mapa načítání (PloadInfo)

Zavaděč kopíruje systém z flash do RAM tak, jak mu tahle mapa říká. Mapa patří k jednomu konkrétnímu
sestavení obrazu `sys`. Stejných 30 slov je v hlavičce aktualizačního souboru pro SD kartu na offsetu
`0x1b8`, s jednou výjimkou popsanou níže.

Hodnoty pro V0.2.5, jak byly přečtené z funkční kamery, vedle mapy, kterou zapisovací program
servisního ELF zapisuje sám od sebe (patří ke staršímu systému uvnitř toho ELF):

| Slovo | Offset | Význam | V0.2.5 (správně) | Výchozí v servisním ELF |
|---|---|---|---|---|
| 0 | `+0x00` | základní adresa načítání (náš výklad) | `0x20000` | `0x20000` |
| 1–5 | `+0x04` | konec části jen pro čtení | `0x6207a0` | `0x61ec00` |
| 6 | `+0x18` | začátek části pro čtení i zápis | `0x69f000` | `0x69d000` |
| 7–11 | `+0x1c` | konec systému | `0x15e5780` | `0x15e37c0` |
| 12 | `+0x30` | délka části jen pro čtení | `0x600798` | `0x5fec00` |
| 18 | `+0x48` | délka části pro čtení i zápis | `0xf4677c` | `0xf467b8` |
| 24 | `+0x60` | LinkerStubStart | `0x419f88` | `0x41a0b0` |
| 25 | `+0x64` | neznámý | `0x18` | `0x18` |
| 26 | `+0x68` | DspBufStart | `0x621000` | `0x61f000` |
| 27 | `+0x6c` | DspBufSize | `0x12a38` | `0x12a38` |

Všechna ostatní slova jsou nulová. Dvě pozorování, která poslouží jako rychlá kontrola:

- „Konec systému“ minus základní adresa načítání se rovná délce těla obrazu `sys`:
  `0x15e5780 − 0x20000 = 0x15c5780`, což je délka v hlavičce obrazu V0.2.5. Výchozí mapa servisního
  ELF dává `0x15c37c0`, délku systému, který byl uvnitř toho ELF.
- Hlavička aktualizačního souboru má ve slově 27 hodnotu `0x7d160`, kamera tam má `0x12a38`.
  V projektu se použila hodnota z kamery.

S mapou, která nepatří k nahranému systému, se systém načte posunutý a neúplný a nemůže běžet,
přestože všechno, co nahrávací nástroj ověřuje, je v pořádku. Právě kvůli tomu zůstala nefunkční
kamera mrtvá i po dvou pokusech o nahrání; viz [unbricking.cs.md](unbricking.cs.md).

`tools/service-elf/pload.py` mapu z kteréhokoli jejího zdroje vypíše a porovná.

<a id="image-headers-and-the-update-file"></a>
## Hlavičky obrazů a aktualizační soubor

Před každým obrazem (v servisním ELF i v aktualizačním souboru) je 256bajtová hlavička, která začíná
sedmi slovy v pořadí little-endian:

| Slovo | Obsah |
|---|---|
| 0 | CRC-32 těla |
| 1 | verze |
| 2 | datum (`year << 16 \| month << 8 \| day`) |
| 3 | délka těla |
| 4 | adresa načtení |
| 5 | příznaky |
| 6 | magická hodnota `0xa324eb90` |

Aktualizační soubor pro SD kartu (`*_FWUPDATE.bin`):

| Offset | Obsah |
|---|---|
| `0x20` | Magická hodnota `0x8732dfe6` |
| `0x24` | Slovo s kontrolním součtem |
| `0x30` | Tabulka dvojic (délka, CRC) pro `sys`, `dsp`, `rom`, `lnx`, `rfs`; délky zahrnují 256bajtové hlavičky |
| `0x1b8` | PloadInfo, 30 slov |
| `0x230` | Pět obrazů jeden za druhým, každý se svou hlavičkou |

Patří k němu soubor `*_CHECK.ch`: MD5 aktualizačního souboru s prohozeným pořadím bajtů uvnitř každého
32bitového slova (`tools/service-elf/make_check.py`).

Obrazy v `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 (48 823 992 bajtů), jak je vypíše
`tools/service-elf/fwsplit.py`:

| Obraz | Délka těla | CRC-32 | Adresa načtení |
|---|---|---|---|
| `sys` | `0x15c5780` | `021c6c32` | `0x20000` |
| `dsp` | `0x3c0800` | `ce8d51cf` | – |
| `rom` | `0x4a7800` | `867f70e0` | – |
| `lnx` | `0x649008` | `c788cbe6` | `0x3a680000` |
| `rfs` | `0xa19000` | `3eb045ff` | – |

Těchto pět obrazů bylo porovnáno s oddíly `mtd1`–`mtd5` funkční kamery a jsou s nimi shodné.
