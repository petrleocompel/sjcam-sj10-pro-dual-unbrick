# Pomůcky pro rozbor firmwaru

English: [README.md](README.md)

Malé skripty pro čtení obrazů firmwaru. Pracují jen se soubory; žádný z nich nekomunikuje
s kamerou. Jak se používaly a jaké adresy se s nimi našly, je v
[docs/firmware-analysis.cs.md](../../docs/firmware-analysis.cs.md).

Co je potřeba: Python 3 a pro `dis32.sh` nástroje příkazové řádky od Applu (`clang` s cílem ARM
a `objdump`). Jiné instalace LLVM by měly fungovat, ale nezkoušely se.

| Soubor | Použití | Co dělá |
|---|---|---|
| `dis32.sh` | `dis32.sh IMAGE BASE START END` | Vypíše disassembly rozsahu adres obrazu ARM32, např. `./dis32.sh sys.bin 0x20000 0x38514 0x38600` |
| `strs.py` | `strs.py IMAGE LISTING [BASE]` | Doplní poznámky do výpisu z `dis32.sh`: dvojice `movw`/`movt` převede na adresy a u každé adresy ukáže řetězec, který na ní leží |
| `xref32.py` | `xref32.py IMAGE BASE ADDR_OR_STRING...` | Najde odkazy na adresu nebo řetězec v obrazu ARM32 (dvojice `movw`/`movt` a slova uložená jako literály) |
| `blxref.py` | `blxref.py IMAGE BASE HEXADDR...` | Najde v obrazu ARM32 instrukce `bl`/`b`, které skáčou na danou adresu: kdo tuhle funkci volá |
| `constxref.py` | `constxref.py IMAGE BASE HEXCONST...` | Najde, kde se skládá 32bitová konstanta, například číslo zprávy (`movw`/`mov` + `movt`), nebo kde je uložená jako literál |
| `xref.py` | `xref.py IMAGE BASE STRING...` | Totéž pro obraz AArch64, například zavaděč (ADRP+ADD, ADR, 64bitové ukazatele) |
| `dis.py` | `dis.py LISTING START END` | Vypíše rozsah adres z výpisu disassembly odděleného tabulátory, ve dvou sloupcích |
| `declog.py` | `declog.py DIR [N]` | Dekóduje kruhový buffer výpisu RTOS, který z RAM uložil `sdcard/webcam/autoexec-diag.ash`, do `DIR/logN.flat.txt` |

Samotné obrazy v repozitáři nejsou. `sys.bin` získáš z aktualizačního souboru výrobce pomocí
`tools/service-elf/fwsplit.py`; zavaděč získáš z výpisu zaváděcí oblasti pomocí
`tools/service-elf/bootarea_split.py`.

Typický postup s obrazem `sys` (ARM32, adresa načtení `0x20000`):

```sh
python3 ../service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/        # -> fw/sys.bin
python3 xref32.py fw/sys.bin 0x20000 "rec_connected_cam_usb_connect"    # where is the string used?
./dis32.sh fw/sys.bin 0x20000 0x38514 0x38700 > f74.txt                 # disassemble around a hit
python3 strs.py fw/sys.bin f74.txt                                      # which strings does it touch?
```

Dlouhé výpisy disassembly kódu výrobce nezveřejňuj. Krátké úryvky, které něco dokládají, jsou jiná
věc.
