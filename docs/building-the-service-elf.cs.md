# Stavba servisního ELF

English: [building-the-service-elf.md](building-the-service-elf.md)

AmbaUSB nahrává do kamery z jediného souboru `.elf`, který obsahuje zapisovací program a všechny
obrazy firmwaru. `tools/service-elf/build_elf.py` vezme existující servisní ELF a nahradí jeho části.
Tahle stránka ukazuje, jak vznikl soubor, který kameru oživil („D“), a jak výsledek zkontrolovat.

Nic na této stránce nesahá na kameru. Všechny skripty pracují se soubory.

## Vstupy

Drž je mimo repozitář nebo ve složce `./work/`, kterou git ignoruje.

| Soubor | Zdroj | Kontrola |
|---|---|---|
| `SJ10Pro_V0.1.0N_20220423.elf` (základ) | Servisní balíček pro SJ10 Pro „N“, který koluje mezi majiteli. Poznámky projektu nezaznamenávají, odkud pochází | 51 935 875 bajtů, SHA-256 `484a025b8e82bf9db19dea4df31dbeef58a47db60148369bd30372ce7289ee73` |
| `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 | Firmware ke stažení od SJCAM pro model Dual Screen | 48 823 992 bajtů, SHA-256 `79780061a3733ad60942bb0dd1a1d8ea8ea6000ced9cdc94cf07f08c3de95e5b` |
| `bld.bin` | Funkční kamera, bloky 2–3 NAND | `0x25338` bajtů, CRC-32 `a3b3b543` |
| `bst.bin` | Funkční kamera, blok 0 NAND, prvních 4096 bajtů | CRC-32 `aa01fad4` |
| `pba.bin` | Funkční kamera, bloky 4–11 NAND | `0x53f40` bajtů, CRC-32 `754477b4` |

Obě hodnoty SHA-256 jsou spočítané z kopií, které měl projekt. Hodnoty CRC patří naší dárcovské
kameře. Tvoje se mohou oprávněně lišit, především u BST, který nese nastavení DDR.

`build_elf.py` má rozložení tohoto jednoho základního ELF pevně v sobě (offsety `.text` a `.fwdata`
v souboru, adresu tabulky obrazů). Při otevření souboru zkontroluje magické hodnoty, velikosti a CRC
obrazů a skončí, pokud nesedí. V materiálech projektu byl také ELF „pseudo N“ pro model Dual Screen
(SHA-256 `54316c9d…`); ten se při prvním pokusu nahrál tak, jak byl, a jako základ se nepoužil.

### Jak získat BLD, BST a PBA

Přečti startovací oblast funkční kamery v USB režimu boot ROM
([reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md)), potom:

```sh
python3 tools/service-elf/bootarea_split.py work/donor/data.bin work/donor/parts
```

```
BOOTSTRAP     block 0 (+1) len=0x1000 mem=0x0 crc=aa01fad4 OK
BOOTLOADER    block 2 (+2) len=0x25338 mem=0x10000000 crc=a3b3b543 OK
FW_UPDATER    block 4 (+8) len=0x53f40 mem=0x20000 crc=754477b4 OK
ARM_TRUST_FW  block 12 (+8) len=0x5020 mem=0x4000 crc=5057c121 OK
HYPERVISOR    block 20: no image length recorded, skipped
user partition table: magic OK, BldMagicCode=ffffffff, pload.bin written
```

### Jak získat obě mapy načítání

`--pload` potřebuje mapu, kterou zapisovací program zapisuje teď (OLD), a mapu, která odpovídá obrazu
`sys`, který se chystáš nahrát (NEW).

```sh
cd tools/service-elf
python3 pload.py extract pload_service_elf_old.txt ../../work/pload_old.bin
python3 pload.py extract ../../work/SJ10PRO_Dual_FWUPDATE.bin ../../work/pload_new.bin --dsp-buf-size 0x12a38
```

Takto vytvořená mapa NEW je bajt po bajtu shodná s mapou v uživatelské tabulce oddílů funkční kamery
(`parts/pload.bin`), takže když máš dárce po ruce, můžeš použít přímo ten soubor. V projektu se mapa
OLD přečetla zpátky z nefunkční kamery po druhém pokusu o nahrání; textový soubor obsahuje stejných
30 slov.

## Stavba

Jediný příkaz:

```sh
python3 tools/service-elf/build_elf.py work/SJ10Pro_V0.1.0N_20220423.elf work/SJ10Pro_V0.2.5_D.elf \
    --bin  work/SJ10PRO_Dual_FWUPDATE.bin \
    --bld  work/donor/parts/bld.bin \
    --bst  work/donor/parts/bst.bin \
    --pba  work/donor/parts/pba.bin \
    --pload work/pload_old.bin work/pload_new.bin \
    --nand kioxia
```

Očekávaný výstup (výpis vstupu zkrácen):

```
Input: work/SJ10Pro_V0.1.0N_20220423.elf
  bst: @0x08023000-0x08024900 len=0x1000 crc=0xc9471986 OK date=2022-04-23 mem=0x0
  bld: @0x08025000-0x0804a900 len=0x25338 crc=0x74489026 OK date=2022-04-23 mem=0x10000000
  ...
Taking sys/dsp/rom/lnx/rfs from work/SJ10PRO_Dual_FWUPDATE.bin
Replacing BLD: work/donor/parts/bld.bin (0x25338 bytes)
Replacing BST: work/donor/parts/bst.bin (0x1000 bytes)
Replacing PBA: work/donor/parts/pba.bin (0x53f40 bytes)
  programmer: PloadInfo rewritten, 15 words in 0x316d8..0x31718: 0x61ec00->0x6207a0, 0x69d000->0x69f000, 0x15e37c0->0x15e5780, 0x5fec00->0x600798, 0xf467b8->0xf4677c, 0x41a0b0->0x419f88, 0x61f000->0x621000
  programmer: NAND parameters toshiba -> kioxia @ 0x1e880
  bld: already has kioxia parameters
  pba: already has kioxia parameters
Output: work/SJ10Pro_V0.2.5_D.elf
  bst: @0x08023000-0x08024900 len=0x1000 crc=0xaa01fad4 OK date=2022-04-23 mem=0x0
  bld: @0x08025000-0x0804a900 len=0x25338 crc=0xa3b3b543 OK date=2022-04-23 mem=0x10000000
  pba: @0x0804b000-0x0809f900 len=0x53f40 crc=0x754477b4 OK date=2022-04-23 mem=0x20000
  atf: @0x080a0000-0x080a5900 len=0x5020 crc=0x5057c121 OK date=2022-04-06 mem=0x4000
  sys: @0x080a6000-0x0966c100 len=0x15c5780 crc=0x021c6c32 OK date=2023-04-21 mem=0x20000
  rom: @0x09a2e000-0x09ed6100 len=0x4a7800 crc=0x867f70e0 OK date=2023-04-21 mem=0x0
  dsp: @0x0966c800-0x09a2d900 len=0x3c0800 crc=0xce8d51cf OK date=2023-04-21 mem=0x0
  lnx: @0x09ed6800-0x0a520100 len=0x649008 crc=0xc788cbe6 OK date=2023-04-21 mem=0x3a680000
  dtb: @0x0a520800-0x0a526900 len=0x5a01 crc=0xe3d78d23 OK date=2022-04-06 mem=0x3a680000
  rfs: @0x0a527000-0x0af40900 len=0xa19000 crc=0x3eb045ff OK date=2023-04-21 mem=0x0
size 51935875
```

Přesně s výše uvedenými vstupy má výstup SHA-256
`facdbc479d1e7146718498abda02da03345ad3efcd6348eccf4751b70a6e03c1`. To je soubor, který se nahrál
a se kterým kamera nastartovala. S BST, BLD nebo PBA z jiné kamery ti vyjde jiný hash; místo něj
porovnej sloupec CRC s hodnotami svého dárce.

Původně soubor vznikl ve třech krocích: B (`--bin --bld --nand kioxia`), potom C z B
(`--bst --pba`), potom D z C (`--pload`). Jediný příkaz dává stejné bajty; to se ověřilo při
sestavování repozitáře, stejně jako každý mezikrok (B `b94d97de…`, C `db37e504…`).

## Co která volba dělá

| Volba | Účinek |
|---|---|
| `--bin FILE` | Vezme `sys`, `dsp`, `rom`, `lnx`, `rfs` i s hlavičkami z aktualizačního souboru pro SD kartu. `atf` a `dtb` zůstanou tak, jak jsou v základu |
| `--bld FILE` | Nahradí tělo zavaděče a přepočítá jeho hlavičku (délka, CRC) |
| `--bst FILE` | Nahradí bootstrap; musí mít přesně 4096 bajtů |
| `--pba FILE` | Nahradí aktualizátor firmwaru; slovo s příznaky v hlavičce se odvodí z délky |
| `--pload OLD NEW` | Najde v zapisovacím programu blok konstant, které obsahují mapu načítání OLD, a každé slovo, které se liší, nahradí jeho hodnotou z NEW. Skončí, pokud konstanty nenajde v jednom bloku nebo některá hodnota chybí |
| `--nand kioxia` | Nahradí sadu 11 slov s parametry NAND v zapisovacím programu a, pokud tam ještě je, i v BLD a PBA. „toshiba“ a „kioxia“ jsou označení, která tento skript používá pro sadu v základním ELF a pro sadu nalezenou v zavaděči funkční kamery |
| `--verify-only` | Vypíše obrazy v ELF a zkontroluje jejich CRC; nic nezapisuje |

Obrazy se znovu rozmístí od začátku `.fwdata` a tabulka adres obrazů v zapisovacím programu se
přepíše. Celková velikost `.fwdata` se nemůže zvětšit; skript skončí, pokud se obrazy nevejdou.

## Kontrola výsledku před nahráním

```sh
python3 tools/service-elf/build_elf.py work/SJ10Pro_V0.2.5_D.elf --verify-only
python3 tools/service-elf/pload.py show work/pload_new.bin
```

1. Všech deset obrazů hlásí `OK`.
2. Výpis stavby obsahuje `PloadInfo rewritten, 15 words`. Když stavíš bez `--pload`, soubor se
   nahraje a ověří bez jediné chyby a kamera nenastartuje.
3. Ve výstupu `pload.py show` se hodnota „end of system − load base“ rovná délce `sys` ve výpisu
   (`0x15c5780` pro V0.2.5).
4. BST, BLD a PBA ukazují CRC obrazů tvého dárce.

Spuštění `--pload` na ELF, který už je upravený, skončí hláškou „none of the OLD values were found“.
To je nejrychlejší způsob, jak rozeznat upravený soubor od neupraveného.

## Omezení

- Postup se použil pro jeden firmware (V0.2.5) na jedné hardwarové variantě. Pro jiný obraz `sys`
  potřebuješ mapu načítání toho obrazu. Její slovo DspBufSize je otevřená otázka: hlavička
  aktualizačního souboru a kamera se neshodují a u V0.2.5 je hodnota z kamery shodou okolností ta,
  kterou zapisovací program už měl. Která je správná pro jiné verze, není známo.
- ATF a device tree (`dtb`) ze základního ELF zůstávají. Nesly stejná CRC jako to, co se přečetlo
  z oddílu ATF funkční kamery (`5057c121`); device tree se neporovnával.
- O stavbu pro rodinu CT/RTL jsme se nepokoušeli.

Pokračuj stránkou [unbricking.cs.md](unbricking.cs.md).
