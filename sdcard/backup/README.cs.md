# Záloha funkční kamery

English: [README.md](README.md)

Zkopíruje na SD kartu všechny oddíly flash, které linuxová část kamery vidí. Z kamery jen čte.
Zálohu si udělej **předtím**, než začneš s funkční kamerou experimentovat, a nech si ji pro sebe:
obsahuje kalibraci a nastavení tvého kusu.

## Použití

1. Zkopíruj `autoexec.ash` a `dump.sh` do kořene karty, na které je aspoň 300 MB volného místa.
2. Vlož kartu, napájej kameru z USB, zapni ji a několik minut ji nech na pokoji.
3. Dej kartu do čtečky karet. Záloha je úplná, když existuje `backup/DONE.txt`.
4. Smaž `autoexec.ash` a `dump.sh` z karty.

`autoexec.ash` (strana RTOS) počká 30 s, než naběhne Linux, a potom ho požádá o spuštění `dump.sh`;
o 30 s později požádá podruhé pro případ, že první volání přišlo moc brzy. `dump.sh` se chrání
zámkovým souborem, takže při jednom startu běží jen jednou.

## Výsledek (firmware V0.2.5, 256MB NAND Kioxia)

`backup/log.txt` zaznamenává `/proc/mtd`, připojené souborové systémy, moduly a MD5 každého obrazu;
`backup/dmesg.txt` je výpis jádra. Po zkopírování do počítače porovnej hodnoty MD5 se soubory.

| Soubor | Oddíl | Velikost | Obsah |
|---|---|---|---|
| `mtd0.bin` | VENDOR_DATA | 0x20000 | Blok 1 NAND: uživatelská tabulka oddílů, včetně mapy načítání (PloadInfo) na offsetu `0x454` |
| `mtd1.bin` | SYS_SW | 0x2a00000 | Obraz systému RTOS |
| `mtd2.bin` | DSP_uCode | 0x600000 | Kód DSP |
| `mtd3.bin` | SYS_DATA | 0x3000000 | Souborový systém ROM |
| `mtd4.bin` | LINUX_Kernel | 0xa00000 | Linuxové jádro |
| `mtd5.bin` | LINUX_RFS | 0x3c00000 | Kořenový souborový systém Linuxu (squashfs) |
| `mtd6.bin` | LINUX_HIBER_IMG | 0x3040000 | |
| `mtd7.bin` | VIDEO_REC_IDX | 0xd80000 | |
| `mtd8.bin` | CALIB | 0x280000 | **Kalibrace tohoto kusu** |
| `mtd9.bin` | USER_SETTING | 0x1c0000 | **Nastavení tohoto kusu** |
| `mtd10.bin`, `mtd11.bin` | DRIVE_A, DRIVE_B | každý 0x680000 | |

Celkem asi 245 MB.

**Součástí nejsou:** bloky NAND 0 a 2–19, ve kterých je bootstrap (BST), systémová tabulka oddílů,
zavaděč (BLD), aktualizační program firmwaru (PBA) a ATF. Linux pro ně nemá žádný oddíl. Dají se
přečíst v USB režimu boot ROM skriptem `tools/stub/run_cam.sh`.

## Stav tohoto skriptu

`dump.sh` je skript, kterým vznikla záloha v tomto projektu (výstupní složka a hlášení přejmenované
do angličtiny, logika beze změny).

`autoexec.ash` **není** soubor, který se spouštěl. Původní vypadal takto:

```
sleep 8
saveimage c:\rtos_test.bin 0x10000000 l 0x40000
sleep 25
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
sleep 25
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
...                                   (the last two lines nine times in all)
```

Vznikl v přesvědčení, že `sleep` počítá vteřiny. Počítá milisekundy, takže čekání trvala 8 ms
a 25 ms, a neví se, proč se jedno z volání přesto dostalo k Linuxu ve správnou chvíli (podle
záznamu se `dump.sh` spustil asi tři vteřiny poté, co jádro nastavilo hodiny). Poznámky projektu
také zaznamenávají, že skripty na SD kartě, které při startu ukládají velké bloky paměti, funkční
kameru zasekly, ale neříkají, který skript to byl; řádek `saveimage` je tady zjevný podezřelý.
Verze v této složce proto ten řádek vypouští a používá čekání, u kterých je jednotka známá. Je
sestavená z příkazů, z nichž každý byl ověřen jinde (`sleep 15000` ve skriptu pro webkameru,
volání `exec2` tady), ale **přesně tenhle soubor se nespouštěl**. Když se nic nestane, prodluž
první čekání.
