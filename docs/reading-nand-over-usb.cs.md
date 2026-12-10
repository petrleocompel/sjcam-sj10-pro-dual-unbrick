# Čtení NAND z USB režimu boot ROM

English: [reading-nand-over-usb.md](reading-nand-over-usb.md)

Boot ROM ti dá přístup do paměti a příkaz k zavolání kódu, nic víc
([boot-rom-usb-mode.cs.md](boot-rom-usb-mode.cs.md)). Aby šla přečíst flash kamery, která
nenastartuje, nahraje projekt do RAM vlastní zavaděč kamery a přes malý stub volá jeho rutiny pro
NAND jednu po druhé. Soubory jsou v [tools/stub](../tools/stub/).

Jen se čte. Žádný stupeň flash nemaže ani do ní nezapisuje a v použité kopii zavaděče jsou obě
operace vyřazené záplatou.

**Platí pro jediný zavaděč**: V0.2.5, 256MB NAND Kioxia, délka `0x25338`, CRC-32 `a3b3b543`.
`patch_bld.py` cokoli jiného odmítne.

## Čeho se tím dosáhlo

- ID čipu NAND mrtvé kamery: `98 DA 90 15 76`, stejný čip jako ve funkční.
- Prvních 2,5 MB flash (bloky 0–19: BST, obě tabulky oddílů, BLD, PBA, ATF) přečtených z obou kamer
  bez jediné chybné stránky, asi šest minut na jeden běh.
- Důkaz, že obsah flash po pokusu o nahrání odpovídal servisnímu souboru bajt po bajtu.
- Zastaralá mapa načítání v uživatelské tabulce oddílů
  ([boot-chain-and-nand.cs.md](boot-chain-and-nand.cs.md#the-load-map-ploadinfo)).

## Jak to funguje

```
host                                 camera RAM
────                                 ──────────
amba_exec ads  ──────────────────►   DRAM controller registers (RAM becomes usable)
amba_exec load ──────────────────►   0x10000000  patched bootloader copy (bld_test.bin)
amba_exec load ──────────────────►   0x10900000  stub.bin
amba_exec w    ──────────────────►   0x109f8000  stage number, 0x109f8300 first page, 0x109f8308 page count
amba_exec jump 0x10900000        ►   stub saves the ROM's registers, runs the stage, restores, returns
            (wait, send nothing)
amba_exec dump ◄──────────────────   0x109f8000  state block
amba_exec dump ◄──────────────────   0x11000000 page data, 0x11800000 spare, 0x11900000 status
```

### Mapa paměti

| Adresa | Použití |
|---|---|
| `0x10000000` | Kopie zavaděče (jeho běžná adresa načtení) |
| `0x10900000` | Stub (4096 bajtů), vstup na offsetu 0 |
| `0x109f0000` | Vrchol zásobníku stubu |
| `0x109f8000` | Stavový blok (`STATE`) |
| `0x10a00000` | Zachycený výstup konzole, nejvýš `0x10000` bajtů |
| `0x11000000` | Data stránek, `0x800` bajtů na stránku |
| `0x11800000` | Rezervní oblasti, `0x80` bajtů na stránku |
| `0x11900000` | Jeden stavový bajt na stránku (návratová hodnota čtecí rutiny; 0 = v pořádku) |

### Co stub dělá kolem stupně

Při vstupu uloží všechny obecné registry a systémové registry EL3, které může zavaděč změnit
(SCTLR, SCR, CPTR, VBAR, TCR, TTBR0, MAIR, ukazatele zásobníku, DAIF), a řídicí slovo časovače na
adrese `0xec170258`. Nastaví vlastní vektory výjimek a zásobník a vynuluje BSS zavaděče. Při výstupu
vyprázdní datovou cache, pokud ji zavaděč zapnul, všechno obnoví, vypne řadič přerušení (ROM nemá
žádné obslužné rutiny) a vrátí se do ROM s maskovanými přerušeními.

### Záplaty v kopii zavaděče

`patch_bld.py` přesměruje několik míst kopie na vstupní body na začátku stubu:

| Offset v BLD | Změna | Proč |
|---|---|---|
| `0x36f0` | Zápis na UART → záznam v RAM | Sériová konzole není; výstup jde přečíst přes USB |
| `0x0830`, `0x0360`, `0x0798` | Čekání na NAND a další příznaky přerušení → omezené smyčky ve stubu | Nekonečné čekání by znamenalo ztrátu USB spojení; při vypršení času se vrátí chybový kód |
| `0x739c` | NOP | Nechá vektory výjimek stubu na místě |
| `0x850c` | Skok | Ignoruje klávesy konzole |
| `0x8544`, `0x8538` | → stub | Zavaděč došel do svého shellu / do obsluhy kláves, místo aby startoval |
| `0x1890`, `0x1ba8`, `0x07d8`, `0x0cb8` | `mov w0, #-1; ret` | **Mazání a zápis NAND vrátí chybu, aniž by sáhly na čip** |
| `0x9d84`, `0x9f9c` | → stub (ne s `--boot`) | Zastaví těsně před skokem do ATF / do jádra |

<a id="bootloader-routines-the-stub-calls"></a>
### Rutiny zavaděče, které stub volá

Adresy jsou offsety v zavaděči, báze `0x10000000`.

| Offset | Rutina |
|---|---|
| `0x1234` | Nastavení pinů (tabulka na `0x25270`) |
| `0x13ac` | Inicializace řadiče NAND |
| `0x13d8` | READ ID |
| `0x16a8` | Konfigurace NAND (blok parametrů na `0x214c0`) |
| `0x1aec` | Čtení stránek: (stránka, počet, buffer pro data, buffer pro rezervní oblast) |
| `0x4374`, `0x659c`, `0x7250` | Nastavení klienta DRAM, tabulky frekvencí hodin, kalibrace zpoždění |
| `0x47e4` | Úplné nastavení hodin |
| `0xa030` | `main` |
| `0x1890`, `0x1ba8` | **Mazání a zápis. Tyhle nikdy nevolej.** |

## Stupně

| Stupeň | Co dělá | Výstupní kód po dokončení | Stav |
|---|---|---|---|
| 1 | Nastavení pinů, inicializace NAND, READ ID (5 a 4 bajty) | 1 | Funguje |
| 4 | Nastavení klienta DRAM, tabulky hodin, kalibrace zpoždění, potom stupeň 3 | 3 | Funguje, na obou kamerách |
| 5 | Úplné nastavení hodin, potom stupeň 3 | 3 | Nikdy nezkoušeno |
| 3 | Nastavení pinů, inicializace a konfigurace NAND, přečtení `count` stránek od `first` | 3 | Samotný selže: bez tabulek hodin čtení stránky nikdy neskončí |
| 2 | `main()` zavaděče se zachycenou konzolí | 2, nebo kód záchytného bodu | Běží, ale ROM se potom zasekla; viz níže |
| 6 | Skok na vstup zavaděče (start z RAM) | nevrátí se | Jako test k ničemu: zdravá kamera takhle nenastartuje |

Výstupní kódy (slovo na `STATE+0x08`):

| Kód | Význam |
|---|---|
| 1, 2, 3 | Stupeň doběhl |
| `0x21`, `0x22`, `0x23` | Vypršel čas v jednom ze tří omezených čekání (přerušení NAND, druhý příznak přerušení, stav příkazu) |
| `0x41`, `0x42` | Zavaděč došel do svého shellu / do větve s klávesami |
| `0x50` | Zastaveno před skokem do ATF (cíl je uložený na `STATE+0x58`) |
| `0x51` | Zastaveno před skokem do jádra |
| `0xe0` | Výjimka; číslo vektoru, ESR, ELR, FAR, SPSR jsou ve stavovém bloku |
| `0x99` | Neznámé číslo stupně |

`st.py` vypíše stavový blok v čitelné podobě.

## Celý běh

Příprava a spuštění jsou v [README složky tools/stub](../tools/stub/README.cs.md). Záznam úspěšného
běhu vypadá takhle (funkční kamera, režim `boot`):

```
01:18:42 unplugged, waiting for reconnect
01:19:14 connected
ec170034: 400f841e
ads: 45 writes done
w 10000000 <- 12345678
10000000: 12345678
load: 152376 bytes at 10000000
load: 4096 bytes at 10900000
01:19:39 nand read, stage 4
...
jump 10900000: sent
dump: 784 bytes from 109f8000
stage 4  exit code 0x3  progress 1279  log bytes 0
...
nand config ret 0, next page 1280
dump: 1280 bytes from 11900000
dump: 163840 bytes from 11800000
dump: 2621440 bytes from 11000000
01:25:16 nand dump done
page status counts: {0: 1280}
```

`page status counts: {0: 1280}` znamená, že všech 1280 stránek se přečetlo bez chyby.

<a id="reading-the-nand-id-only"></a>
## Čtení samotného ID čipu NAND

`run_cam.sh` stupeň 1 nepoužívá. Ručně, po inicializaci DRAM a obou nahráních:

```sh
A=../bootrom-usb/amba_exec
$A w 0x109f8000 1 w 0x109f8004 0 jump 0x10900000
sleep 5
$A dump 0x109f8000 0x310 st1.bin
python3 st.py st1.bin
```

```
stage 1  exit code 0x1  progress 4  log bytes 0
read-id(5): ret 0  bytes 98 da 90 15 76 00 00 00
read-id(4): ret 0  bytes 98 da 90 15 00 00 00 00
```

Výstup pochází z uloženého stavového souboru projektu. Pětivteřinové čekání je odhad pro tenhle
popis; stupeň je krátký.

## Na co si dát pozor

- **Nejdřív tabulky hodin.** Bez volání `0x659c` a `0x7250` (dělá je stupeň 4) se čtení stránky
  nikdy nedokončí. Samotný stupeň 3 skončil s výstupním kódem `0x22`.
- **Stupeň 2 a časovač.** Když doběhla funkce `main()` zavaděče, ROM odpověděla na jedno čtení a pak
  se odmlčela. Příčina: zavaděč zastaví časovač (`0xec170258 = 1`), na který čeká zpožďovací smyčka
  ROM. Stub teď to slovo ukládá a obnovuje. **Tahle oprava nebyla vyzkoušená.**
- **Ticho, dokud stub běží.** Mezi `jump` a koncem stupně žádné USB požadavky.
  `run_cam.sh` při čtení stránek čeká 30 s a první zpětné čtení zkusí ještě jednou po dalších 40 s.
- **Mezi stupni nahraj kopii zavaděče znovu.** Zavaděč si za běhu mění vlastní data; skript před
  dalším stupněm nahraje čerstvou kopii.
- **Zaseklou ROM** spraví jen odpojení a nový vstup do USB režimu.
- **„Enter ATF“ není test startu.** I se zastaralou mapou načítání zavaděč došel ke skoku do ATF,
  protože čte to, co mapa říká. A start z RAM nerozběhne ani zdravou kameru.

## Po výpisu

```sh
python3 tools/service-elf/bootarea_split.py OUT/data.bin OUT/parts
python3 tools/service-elf/pload.py show OUT/parts/userptb.bin
```

Výpisy obsahují kód výrobce a data tvé kamery. Nezveřejňuj je.

## Bezpečnostní pravidla

- Číst funkční kameru tímhle způsobem je přijatelné; cokoli jiného na funkční kameře ne.
- Rutiny pro mazání (`0x1890`) a zápis (`0x1ba8`) nikdy nevolej a jejich záplaty neodstraňuj.
- Když je v USB režimu připojená funkční kamera, nech AmbaUSB zavřené, nebo aspoň nesahej na jeho
  tlačítko nahrávání.
