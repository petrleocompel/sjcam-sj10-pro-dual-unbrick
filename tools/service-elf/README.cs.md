# Nástroje pro servisní ELF a soubory firmwaru

English: [README.md](README.md)

Skripty v Pythonu, které pracují jen se soubory. Žádný z nich nekomunikuje s kamerou. Python 3,
standardní knihovna. Celý postup je v
[docs/building-the-service-elf.cs.md](../../docs/building-the-service-elf.cs.md).

| Soubor | Co dělá |
|---|---|
| `build_elf.py` | Postaví servisní `.elf` pro AmbaUSB z už existujícího: vymění `sys/dsp/rom/lnx/rfs` za ty z aktualizačního souboru pro SD kartu, nahradí BLD, BST a PBA, přepne sadu parametrů NAND a přepíše mapu načítání (PloadInfo) ve vestavěném zapisovacím programu. `--verify-only` vypíše obrazy v ELF a zkontroluje jejich CRC. |
| `pload.py` | Ukáže, vytáhne a porovná mapu načítání z tabulky oddílů, z výpisu zaváděcí oblasti, z hlavičky aktualizačního souboru, ze surového souboru o 0x78 bajtech nebo z textového souboru. |
| `pload_service_elf_old.txt` | Mapa načítání, kterou zapisuje neupravený výchozí ELF (30 slov). Vstup pro `build_elf.py --pload` jako strana OLD. |
| `bootarea_split.py` | Vyřízne BST, BLD, PBA, ATF, obě tabulky oddílů a mapu načítání z výpisu zaváděcí oblasti pořízeného skriptem `tools/stub/run_cam.sh` a každý obraz zkontroluje proti CRC v tabulce oddílů. |
| `fwsplit.py` | Rozdělí aktualizační soubor pro SD kartu na `sys/dsp/rom/lnx/rfs` (`.hdr` + `.bin`) a kontroluje CRC. |
| `fwscan.py` | Vypíše hlavičku a tabulku oddílů aktualizačního souboru a hledá magické hodnoty souborových systémů. |
| `make_check.py` | Vytvoří soubor `*_CHECK.ch`, který patří k `*_FWUPDATE.bin` (MD5 s prohozenými bajty uvnitř každého 32bitového slova). |

`build_elf.py` a `fwscan.py` jsou skripty použité v projektu (s přeloženými hlášeními). `pload.py`,
`bootarea_split.py` a `fwsplit.py` vznikly pro tenhle repozitář, aby nahradily kroky, které se
předtím dělaly ručně; zkontrolovaly se proti souborům projektu (stejné bajty na výstupu, stejný
výsledný ELF), ale vlastním nahráváním do kamery neprošly.

## Soubory, které si musíš přinést

Žádný z nich se nesmí commitnout; `.gitignore` je do repozitáře nepustí.

| Soubor | Odkud je | Referenční hodnoty |
|---|---|---|
| Výchozí servisní ELF `SJ10Pro_V0.1.0N_20220423.elf` | Servisní balík pro SJ10 Pro (verze „N“), který koluje mezi majiteli; poznámky projektu jeho zdroj neuvádějí. | 51 935 875 bajtů, SHA-256 `484a025b8e82bf9db19dea4df31dbeef58a47db60148369bd30372ce7289ee73` |
| `SJ10PRO_Dual_FWUPDATE.bin` V0.2.5 (2023.04.21) | Firmware ke stažení od SJCAM pro SJ10 Pro Dual Screen | 48 823 992 bajtů, SHA-256 `79780061a3733ad60942bb0dd1a1d8ea8ea6000ced9cdc94cf07f08c3de95e5b` |
| `bld.bin`, `bst.bin`, `pba.bin` | **Funkční kamera stejné hardwarové varianty** (výpis zaváděcí oblasti, potom `bootarea_split.py`) | BLD `0x25338` bajtů, CRC `a3b3b543`; BST `0x1000` bajtů, CRC `aa01fad4`; PBA `0x53f40` bajtů, CRC `754477b4` |
| Nová mapa načítání | `pload.py extract` z aktualizačního souboru (s `--dsp-buf-size 0x12a38`) nebo z tabulky oddílů funkční kamery | viz `pload.py show` |

Obě hodnoty SHA-256 jsou spočítané z kopií těch souborů, které měl projekt. BST nese nastavení DDR;
jestli hodnoty z naší dárcovské kamery vyhovují i jiným kusům, se neví.

## Stručný přehled

```sh
# what is in an ELF / an update file
python3 build_elf.py BASE.elf --verify-only
python3 fwscan.py SJ10PRO_Dual_FWUPDATE.bin

# boot images and partition tables out of a dump
python3 bootarea_split.py dump/data.bin parts/

# the load map
python3 pload.py show parts/userptb.bin
python3 pload.py extract SJ10PRO_Dual_FWUPDATE.bin pload_new.bin --dsp-buf-size 0x12a38
python3 pload.py extract pload_service_elf_old.txt pload_old.bin
python3 pload.py diff pload_new.bin parts/userptb.bin

# the service ELF
python3 build_elf.py BASE.elf OUT.elf --bin SJ10PRO_Dual_FWUPDATE.bin \
    --bld parts/bld.bin --bst parts/bst.bin --pba parts/pba.bin \
    --pload pload_old.bin pload_new.bin --nand kioxia
```

## Bezpečnost

Tyhle skripty kameře ublížit nemůžou. ELF, který vyrobí, ano: zapisovací program AmbaUSB před
zápisem **smaže celou flash**. Nahrávej jen do kamery, která už je nefunkční, a až po přečtení
[docs/unbricking.cs.md](../../docs/unbricking.cs.md).
