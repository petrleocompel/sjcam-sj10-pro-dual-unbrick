# Informace o zařízení

English: [README.md](README.md)

Posbírá pár údajů o běžící kameře na SD kartu. Z kamery jen čte. Použij ho stejně jako zálohovací
skript: zkopíruj `autoexec.ash` a `info.sh` do kořene karty, nastartuj kameru, počkej minutu
a kartu přečti. Výsledek je ve složce `info/`:

| Soubor | Obsah |
|---|---|
| `fdt.dtb` | Device tree, se kterým bylo jádro spuštěno |
| `log.txt` | `/proc/iomem`, příkazová řádka jádra z device tree, uzel NAND z device tree, `/proc/ambarella` a pár slov zavaděče přečtených z RAM pomocí `devmem` |
| `DONE.txt` | Zapisuje se jako poslední |

`info.sh` je skript projektu z druhého kola (přejmenovaný, logika beze změny). Stejně jako u zálohy
používá zdejší `autoexec.ash` přepracované časování a přesně v této podobě se nespouštěl.

Původní startovací skript také ukládal dvě oblasti paměti přímo z RTOS:

```
savebin c:\bld_ram.bin 0x10000000 l 0x100000
...
savebin c:\atf_ram.bin 0x4000 l 0x8000
```

První z nich fungoval aspoň jednou a vytvořil 1MB obraz RAM, ve které sedí zavaděč. Oba řádky jsou
tady vynechané, protože se později zjistilo, že skripty, které při startu ukládají velké bloky
paměti, funkční kameru zasekávají. Pokud takový výpis potřebuješ, dej `savebin` až dlouho po
startu, tak jak to dělá `sdcard/webcam/autoexec-diag.ash` minutu po něm; pro tyto adresy se tahle
varianta nezkoušela.
