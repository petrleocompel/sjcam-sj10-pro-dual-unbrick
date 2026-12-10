# Hardware a varianty

English: [hardware.md](hardware.md)

Co se ví o kameře, kterou se tento repozitář zabývá, a jak poznáš, jestli je ta tvoje stejná.
Všechno v první tabulce bylo změřeno na dvou kusech; údaje o variantách níže jsou zčásti z řetězců
ve firmwaru a zčásti z doslechu a jsou tak označené.

## Kamera, na které tahle práce vznikla

| | |
|---|---|
| Model | SJCAM SJ10 Pro Dual Screen (řetězec modelu ve firmwaru `SJ10ProDualSCR`) |
| SoC | Ambarella H22 (AmbaUSB ho uvádí jako `S5L(H2S/H22)`), jádra ARM Cortex-A53 |
| RAM | LPDDR3 (konfigurace desky v nástroji výrobce je `H22.LPDDR3.NAND`); nástroj nastavuje 1024 MB a mapa paměti Linuxu končí na `0x40000000` |
| Flash | SLC NAND Toshiba/Kioxia TC58NVG1S3H, 256 MiB, stránka 2048 bajtů, 128 bajtů oblasti spare na stránku, mazací bloky 128 KiB, 8bitové BCH ECC |
| ID čipu NAND | `98 DA 90 15 76` |
| WiFi | Broadcom BCM4345 revize 9 na SDIO, 2,4 a 5 GHz (modul jádra `bcmdhd` 100.10.545.16, firmware čipu 7.45.96.123). Podrobnosti a jeho pády: [ip-camera.cs.md](ip-camera.cs.md) |
| Panely displejů (řetězce ve firmwaru) | `ZH013X2555A`, `SJCAM9806E` |
| Software | Dvousystémové řešení Ambarella (dual-OS): kameru řídí RTOS, vedle něj běží Linux 4.9.0 („AmbaLink“) a jsou v něm síťové programy (například `AmbaRTSPServer`) |
| Firmware | V0.2.5 (2023.04.21) |

K dispozici byly dva kusy: jeden funkční a jeden, který po aktualizaci firmwaru z SD karty „nejspíš
špatným souborem“ už nenastartoval. Oba mají stejný čip NAND a hlásí stejný strap registr.

Baterie těchto kusů byla mrtvá. Obě kamery běží jen z USB napájení, s vyjmutou baterií.

### Strap registr

V USB režimu boot ROM se z registru `0xec170034` na obou kamerách čte `0x400f841e`. Dekódováno:
start z NAND, BCH ECC, stránky 2048 bajtů, oblast spare 16:1 (128 bajtů), 4 KB zaváděcího kódu.

### Jak se hlásí na USB

| VID:PID | Název | Kdy |
|---|---|---|
| `4255:0010` | „H2“ (výrobce „Amba“) | USB režim boot ROM ([jak do něj vstoupit](boot-rom-usb-mode.cs.md)) |
| `4255:0001` | „Ambarella USB generic class“ | Vlastní zavaděč AmbaUSB běžící z RAM, během nahrávání |
| `070a:4026` | „A9 Platform“ (výrobce „AmbarellaInc“) | Běžný provoz: velkokapacitní úložiště (třída 8) |
| `4255:00bf` | „Amba Video Class H264“ | Režim webkamery ([usb-webcam.cs.md](usb-webcam.cs.md)), třída EF/02/01 |

### Mapa paměti z pohledu Linuxu

Z výpisu jádra funkční kamery: oblast RTOS `0x00020000`–`0x3a000000`, sdílená paměť
`0x3a000000`–`0x3a600000`, Linux dostává 90 MB nad tím. Linux startuje s
`root=/dev/mtdblock5 rootfstype=squashfs console=ttyS1` a spouští tři ze čtyř jader.

## Varianty

Název modelu hardware neurčuje. Existují nejméně dvě rodiny a jejich soubory firmwaru nejsou
zaměnitelné:

| | „Dual“ (tento repozitář) | „CT“ / „RTL“ |
|---|---|---|
| Název aktualizačního souboru | `SJ10PRO_Dual_FWUPDATE.bin` | `SJ10PRO_RTL_FWUPDATE.bin` |
| Zkoumaný firmware | V0.2.5 | V0.3.1CT |
| WiFi | Broadcom (`bcmdhd`) | Realtek `8821cs` |
| Řetězec panelu | `ZH013X2555A` / `SJCAM9806E` | `wdf9648w` |
| NAND | 256 MB | 128 MB |

Sloupec CT pochází jen z přečtení souboru firmwaru V0.3.1CT; žádná kamera CT k dispozici nebyla.
Majitelé také uvádějí řadu „RTL“ s revizemi hardwaru V1.2 a V1.4, které se zvenku nedají spolehlivě
rozeznat. To je z doslechu a neověřovalo se to.

Balíčky firmwaru nasbírané pro projekt, podle jejich názvů: R0.1.5, R0.1.9, R0.2.2
(všechny s datem 2023-01-29), V0.2.4 (2022-12-20), V0.2.5 (2023-04-21) pro rodinu Dual a V0.2.7CT
(2023-08-30), V0.3.1CT (2023-12-15) pro rodinu CT.

### Jak poznat, co máš

- **Funkční kamera:** verze firmwaru je v menu. Záloha ze strany Linuxu
  ([sdcard/backup](../sdcard/backup/)) zaznamená čip NAND a jeho velikost do `dmesg.txt`.
- **Soubor firmwaru:** rodinu prozradí název aktualizačního souboru, který tvoje kamera přijímá
  (`Dual` nebo `RTL`).
- **Mrtvá kamera:** přečti ID čipu NAND v USB režimu boot ROM stubem, stupeň 1
  ([reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md)). `98 DA 90 15 76` je tady popsaný
  256MB čip. Samotný stub je postavený pro zavaděč V0.2.5, takže na jiné variantě je i tenhle krok
  pokus.

**Všechno v tomto repozitáři (adresy, offsety, skripty, postup pro servisní soubor) platí pro
firmware V0.2.5 (2023.04.21) na variantě s 256MB NAND Kioxia.** Nic z toho se nezkoušelo na kameře
CT/RTL.

<a id="loose-ends"></a>
## Nedořešené věci

- Červená LED blikající s frekvencí 1 Hz: firmware obsahuje řetězec `SGM41511`, což je nabíjecí
  obvod, jehož stavový výstup bliká s frekvencí 1 Hz, když je nabíjení pozastavené, například bez
  baterie. Pokud je LED zapojená na tento výstup, blikání neříká nic o tom, jestli firmware běží.
  Zapojení na desce nebylo ověřeno.
- Vlastní sériová čísla kamery tu nejsou k ničemu potřeba.
