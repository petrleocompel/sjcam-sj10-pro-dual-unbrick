# Stub: spouštění vlastních rutin zavaděče kamery z USB režimu boot ROM

English: [README.md](README.md)

Boot ROM umí číst a zapisovat paměť a skočit na adresu. Flash NAND číst neumí. Zavaděč kamery (BLD)
to umí. Stub nahraje do RAM upravenou kopii BLD, zavolá pár jeho rutin a vrátí se do ROM, takže se
výsledky dají přečíst zpátky přes USB. Takhle se z kamery, která nestartovala, přečetlo ID čipu
NAND a prvních 2,5 MB flash (zaváděcí oblast a obě tabulky oddílů). Souvislosti a na co si dát
pozor: [docs/reading-nand-over-usb.cs.md](../../docs/reading-nand-over-usb.cs.md).

**Všechno tady platí pro jedno jediné sestavení zavaděče**: SJ10 Pro Dual Screen, firmware V0.2.5,
256MB NAND Kioxia, délka BLD `0x25338`, CRC-32 `a3b3b543`. Adresy rutin v `stub.s` a offsety úprav
v `patch_bld.py` nemají pro žádné jiné sestavení smysl.

## Soubory

| Soubor | Co to je | Vliv na kameru |
|---|---|---|
| `stub.s` | Zdrojový kód stubu pro AArch64 (běží na `0x10900000`, EL3). Uloží kontext ROM, provede stupeň zvolený na `0x109f8000`, obnoví kontext a vrátí se. | Běží v RAM. Stupně 1, 3, 4, 5 čtou NAND. Žádný stupeň do ní nezapisuje. |
| `asm.sh` | `./asm.sh NAME` přeloží `NAME.s` pomocí clang do plochého `NAME.bin` (nástroje Applu; skript rozebírá objektový soubor Mach-O). | Žádný (místní překlad) |
| `patch_bld.py` | Vyrobí zkušební kopii BLD určenou jen pro RAM: konzole do záznamu v RAM, omezená čekání, **mazání a zápis NAND vypnuté**, záchytné body před skoky do ATF a jádra. Odmítne každý vstup, který není očekávaný BLD. | Žádný (pracuje se soubory) |
| `run_cam.sh` | Celý postup: počká na čerstvé připojení v USB režimu, inicializuje DRAM, nahraje kopii BLD a stub, přečte stránky 0–1279 a stáhne je. Volitelné režimy `log` a `boot`. | **Komunikuje s kamerou.** Čte flash, zapisuje jen do RAM. |
| `st.py` | Dekóduje stavový blok stubu (`stN.bin`) a volitelně i zachycený výpis konzole. | Žádný (pracuje se soubory) |
| `t1.s` | První zkušební kód: zaznamená prostředí, které poskytuje ROM (úroveň výjimek, ukazatel zásobníku, link registr), a vrátí se. | Běží v RAM |

## Příprava

Potřebuješ tři věci, které v repozitáři nejsou:

1. `bld.bin`: tělo zavaděče z firmwaru tvé kamery. Z funkční kamery stejné varianty ho dostaneš
   z výpisu zaváděcí oblasti pomocí `tools/service-elf/bootarea_split.py`. K pořízení prvního výpisu
   už ale BLD potřebuješ, takže úplně první kopie musí přijít odjinud. V tomhle projektu začala jako
   výpis RAM běžící kamery, kde zavaděč zůstává na `0x10000000` (viz
   [docs/sd-card-scripting.cs.md](../../docs/sd-card-scripting.cs.md)). Ten výpis se nedá použít
   tak, jak je: 223 bajtů v datové oblasti (`0x230b1`–`0x240cd`) se za běhu změnilo. Jak se
   obnovily, zaznamenáno není; výsledek se později ukázal jako bajt po bajtu shodný s kopií
   přečtenou z NAND.
2. Inicializační skript DRAM `h22_lpddr3_456MHz.ads` z AmbaUSB 4.0.8 od výrobce
   (`AmbaUSB.app/Contents/Resources/ambausb-4.0.8/platform/S5L/ads/`).
3. `../bootrom-usb/amba_exec`, přeložený příkazem `make -C ../bootrom-usb`.

```sh
./asm.sh stub                                   # -> stub.bin (4096 bytes)
python3 patch_bld.py bld.bin bld_test.bin       # hooks before ATF and kernel
python3 patch_bld.py bld.bin bld_boot.bin --boot  # only needed for the "boot" mode
```

`run_cam.sh` čeká `stub.bin`, `bld_test.bin` a `bld_boot.bin` vedle sebe. Git je ignoruje;
necommituj je.

## Spuštění

```sh
./run_cam.sh OUTDIR          # read the boot area
./run_cam.sh OUTDIR log      # ... then run the bootloader's main() and fetch its console output
./run_cam.sh OUTDIR boot     # ... then try to start the bootloader from RAM
```

Skript spusť s odpojenou kamerou (nebo s připojenou: nejdřív počká, až zařízení zmizí) a potom
kameru připoj v USB režimu boot ROM. Nesahej na ni, dokud skript neohlásí konec. Samotné čtení trvá
asi šest minut. Proměnné prostředí: `ADS=/path/file.ads`, `AMBA_EXEC=/path/amba_exec`, `QUIET=1`
(bez mluvených hlášení).

Výstup v `OUTDIR`:

| Soubor | Obsah |
|---|---|
| `run.log` | Všechno, co skript udělal, s dekódovaným stavem po každém stupni |
| `data.bin` | Stránky 0–1279 = prvních `0x280000` bajtů flash (bloky 0–19) |
| `spare.bin` | 128 bajtů rezervní oblasti na stránku |
| `status.bin` | Jeden bajt na stránku: návratová hodnota čtecí rutiny zavaděče, 0 = bez chyby |
| `st4.bin`, `st5.bin`, `st2.bin`, `st6.bin` | Surový stavový blok po příslušném stupni |
| `log2.bin` / `log6.bin` | Zachycená konzole zavaděče (režimy `log` / `boot`) |

Potom výpis rozděl na části:

```sh
python3 ../service-elf/bootarea_split.py OUTDIR/data.bin OUTDIR/parts
```

## Stupně

Číslo stupně je slovo na adrese `0x109f8000`.

| Stupeň | Co dělá | Stav |
|---|---|---|
| 1 | Nastavení pinů, reset NAND, READ ID | Funguje |
| 4 | Tabulky hodin, potom čtení stránek | Funguje, na obou kamerách |
| 5 | Čtení stránek po úplném nastavení hodin zavaděčem | Nikdy nezkoušeno (jen záložní cesta v `run_cam.sh`) |
| 3 | Čtení stránek bez tabulek hodin | Nefunguje: čtení nikdy neskončí (návratový kód `0x22`) |
| 2 | `main()` zavaděče se zachycenou konzolí | Běží, ale ROM se potom zasekla. Oprava ve stubu (uložení a obnovení časovače) je **nezkoušená** |
| 6 | Skok na vstupní bod zavaděče (start z RAM) | Takhle nenastartuje ani zdravá kamera, takže test nic neříká |

## Bezpečnostní pravidla

- Upravená kopie BLD má mazání a zápis vypnuté. `run_cam.sh` o ně nikdy nežádá. Nech to tak:
  **rutiny zavaděče pro mazání (`0x1890`) a zápis (`0x1ba8`) nikdy nevolej.**
- Funkční kamera je jen ke čtení. `run_cam.sh` běžel na funkční kameře jednou, v režimu `boot`:
  čtení se povedlo, ke startu z RAM nedošlo a majitel hlásí, že se kamera dál normálně zapíná.
- Dokud stub běží, neposílej přes USB nic. Skript proto čeká pevně danou dobu.
- Nejdřív zavři AmbaUSB, Wattson, Helium, adb a podobné programy. Pokud musí AmbaUSB zůstat
  otevřené a funkční kamera je připojená v USB režimu, neklikej na jeho tlačítko nahrávání (šipku).
- Když ROM přestane odpovídat, kameru odpoj a vstup do USB režimu znovu.
