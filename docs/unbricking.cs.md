# Oživení přes USB režim boot ROM

English: [unbricking.md](unbricking.md)

Jak se podařilo oživit jednu kameru SJ10 Pro Dual Screen, která už nestartovala, s nástrojem AmbaUSB
od výrobce čipu a s přestavěným servisním souborem. **Ověřeno přesně na jedné kameře.** Než začneš,
přečti si celou stránku; krok s nahráváním smaže všechno, co je ve flash kamery.

> **Riziko.** Zapisovací program AmbaUSB před zápisem smaže celou NAND (kromě vadných bloků).
> Kalibrace kusu, jeho nastavení a jakýkoli firmware, který tam byl, jsou potom pryč, ať už kamera
> nastartuje, nebo ne. Dělej to jen s kamerou, která už je mrtvá, nikdy s funkční.

## Co se stalo

Kamera přestala startovat po aktualizaci firmwaru z SD karty, „nejspíš špatným souborem“. Který
soubor to byl a jakou verzi měla kamera předtím, se neví. **Původní příčina nefunkčnosti se nikdy
nezjistila.** Flash i hardware se ukázaly být v pořádku.

| Pokus | Servisní soubor | Výsledek |
|---|---|---|
| 1 | Hotový ELF „pseudo N“ ze servisního balíčku | Nahráno. Nenastartovala. Navíc nahradil původní BST a BLD verzemi první generace, nový problém navrch k tomu starému |
| 2 | „B“: BLD z funkční kamery + obrazy V0.2.5 + parametry NAND pro čip Kioxia | Všechny oddíly se ověřily jako v pořádku. Nenastartovala |
| 3 | „C“: B + BST a PBA z funkční kamery | Všechny oddíly se ověřily jako v pořádku. Nenastartovala |
| 4 | „D“: C + opravená mapa načítání | Všechny oddíly se ověřily jako v pořádku. **Nastartovala** |

Během těchhle pokusů se zaváděcí oblast obou kamer přečetla zpět přes USB a porovnala
([reading-nand-over-usb.cs.md](reading-nand-over-usb.cs.md)). Obsah flash odpovídal tomu, co se
zapsalo, bajt po bajtu, a zavaděč spuštěný z RAM všechno přečetl a došel až k „Enter ATF“. Rozdíl
byl v 15 slovech uživatelské tabulky oddílů.

<a id="the-ploadinfo-pitfall"></a>
### Past jménem PloadInfo

Servisní ELF obsahuje malý zapisovací program, který AmbaUSB spustí v kameře. Ten zapisuje obrazy a
zapisuje i tabulky oddílů. Do uživatelské tabulky oddílů ukládá **mapu načítání** (PloadInfo: kde
v RAM skončí části systému jen pro čtení a pro čtení i zápis a jak jsou dlouhé). Tu mapu nebere
z obrazu `sys`, který jsi mu dal. Bere ji z konstant zakompilovaných do zapisovacího programu, a ty
patří k systému, který byl v ELF původně.

Když obraz `sys` nahradíš novějším, mapa je zastaralá. Zavaděč pak zkopíruje systém do RAM posunutý
a neúplný. Nic nemůže běžet, a přesto:

- AmbaUSB hlásí úspěch a u každého oddílu „Program OK“, protože každý obraz ve flash opravdu je,
  neporušený;
- zavaděč přečte všechno, co mu mapa řekne, a bez chyby pokračuje k „Enter ATF“.

Náprava je přepsat konstanty v zapisovacím programu (`build_elf.py --pload`). Čísla jsou v
[boot-chain-and-nand.cs.md](boot-chain-and-nand.cs.md#the-load-map-ploadinfo).

Jestli by B nastartovalo jen s opravenou mapou načítání (tedy s BST a PBA ze servisního balíčku), se
nezkoušelo. BST funkční kamery se od BST z balíčku liší v osmi slovech nastavení DDR, proto D
používá BST z funkční kamery.

## Co potřebuješ

| Položka | Poznámky |
|---|---|
| Počítač s AmbaUSB | Použitá byla verze 4.0.8 pro macOS. Je to nástroj Ambarelly a není přiložený; sežeň si ho sám |
| Výchozí servisní ELF | `SJ10Pro_V0.1.0N_20220423.elf`; viz [building-the-service-elf.cs.md](building-the-service-elf.cs.md) |
| Aktualizační soubor V0.2.5 | `SJ10PRO_Dual_FWUPDATE.bin` z firmwaru ke stažení u výrobce |
| BLD, BST a PBA z funkční kamery stejné varianty | Přečtené pomocí `tools/stub/run_cam.sh`; tohle je ta část, kterou si nestáhneš |
| Ohnutá kancelářská sponka | [boot-rom-usb-mode.cs.md](boot-rom-usb-mode.cs.md) |

Když nemáš funkční dvojče, nemáš pro svou desku žádný BST, o kterém víš, že je dobrý. Postup, jak je
tady ověřený, na něm stojí.

## Postup

### 1. Ověř, že jde o stejný hardware

Přečti ID čipu NAND mrtvé kamery (stupeň 1 stubu). Musí být `98 DA 90 15 76`. Čip 128 MB znamená
kameru CT/RTL a nic z toho, co tu je, pro ni neplatí. Viz [hardware.cs.md](hardware.cs.md).

### 2. Postav servisní soubor

Postupuj podle [building-the-service-elf.cs.md](building-the-service-elf.cs.md). Než půjdeš dál,
zkontroluj jeho výstup:

- u každého obrazu je `OK`;
- je tam řádek `programmer: PloadInfo rewritten, 15 words ...`;
- `0x15e5780` (konec systému) minus `0x20000` se rovná vypsané délce `sys`, `0x15c5780`.

### 3. Nastav AmbaUSB

- Čip: `S5L(H2S/H22)`.
- Konfigurace desky: `H22.LPDDR3.NAND`.
- Firmware: tvůj servisní ELF.
- **Verify: zapnuto.** Bez toho nedostaneš výsledek pro jednotlivé oddíly.
- Úroveň zpráv 4, aby byl záznam k něčemu: `MsgLevel=4` v sekci `[General]` souboru
  `~/.config/Ambarella/ambausb.conf`.

Použij neupravenou instalaci AmbaUSB.

### 4. Zavři všechno ostatní

Zavři každý program, který může sahat na USB zařízení (tady: Wattson, Helium, adb). Když na kameru
sáhne jiný program, boot ROM přestane odpovídat a spojení je ztracené.

### 5. Spusť AmbaUSB se záznamem

Z terminálu, aby se zprávy nástroje uchovaly
(v [tools/macos](../tools/macos/) je `guard.sh`):

```sh
(/bin/sleep 4; tools/macos/guard.sh >> "$LOGDIR/guard.log" 2>&1) &
exec script -q "$LOGDIR/ambausb-run.log" /Applications/AmbaUSB.app/Contents/MacOS/AmbaUSB
```

### 6. Připoj kameru v USB režimu boot ROM a nahraj

Baterie venku, kontakty zkratované, zapojit, pustit ([podrobnosti](boot-rom-usb-mode.cs.md)).
AmbaUSB zařízení ukáže. Jednou klikni na tlačítko nahrávání (šipka) a na nic nesahej, dokud to
neskončí.

Co ukázal záznam úspěšného běhu:

| Čas | Událost |
|---|---|
| 0 s | Nalezeno zařízení `4255:0010` („USB Mode“) |
| +15 s | Nahrávání začalo: inicializační skript DRAM, potom se nahraje a spustí vlastní zavaděč AmbaUSB |
| +29 s | Kamera se na USB ohlásí znovu jako „Ambarella USB generic class“ („Amboot Mode“); začíná nahrávání servisního ELF |
| +37 s | `Firmware (50489376 bytes) is transfered!`, kamera se odpojí a zapisuje flash |
| +57 s | Kamera se na USB ohlásí znovu a oznámí výsledek |

### 7. Přečti výsledek

„Success“ v okně znamená jen to, že se povedl přenos souboru. Výsledek zápisu je v záznamu:

```
Partition bst: Program OK
Partition bld: Program OK
Partition spl: Program OK
Partition sec: Program OK
Partition bak: Program OK
Partition rmd: Program OK
Partition rom: Program OK
Partition dsp: Program OK
```

Všech osm vypsaných oddílů musí hlásit `Program OK`. Tyhle řádky se objeví jen se zapnutou volbou
Verify.

### 8. Start

Ukonči AmbaUSB, odpoj kameru a potom ji normálně zapni bez SD karty. Oživená kamera naběhla jen na
napájení z USB, bez baterie a bez karty, a zhruba čtvrt minuty po novém zapojení se na počítači
objevila jako úložné zařízení (`070a:4026` „A9 Platform“).

## Po úspěšném nahrání

- Kamera běží s výchozím nastavením. Její kalibrační data jsou pryč; vliv na kvalitu obrazu se
  neposuzoval.
- V době psaní na oživeném kusu **ještě nebylo zkontrolováno**: WiFi, nahrávání, oba displeje, verze
  zobrazená v menu. Testy webkamery, které po oživení následovaly
  ([usb-webcam.cs.md](usb-webcam.cs.md)), proběhly, pokud je ze záznamů projektu vidět, na tomhle
  kusu.

## Když pořád nestartuje

1. Přečti zpět zaváděcí oblast a obě tabulky oddílů
   (`tools/stub/run_cam.sh OUT`), rozděl výpis (`bootarea_split.py`) a porovnej:
   `pload.py diff OUT/parts/userptb.bin pload_new.bin` musí říct `identical` a BST, BLD a PBA musí
   mít ta CRC, která jsi do souboru dal.
2. Když tohle všechno sedí, zbývá: jiná hardwarová varianta, chybějící kalibrace (dala by se
   zkopírovat ze zálohy `mtd8`/`mtd9` funkční kamery; **nezkoušeno**), nebo závada hardwaru.
3. Dalším krokem by bylo zjistit, jak daleko se start z flash dostane, třeba na UART nebo se
   zavaděčem, který umí hlásit přes USB. Projekt tam jít nepotřeboval.

Režim stubu „start z RAM“ nepoužívej jako test, jestli by kamera nastartovala: zdravá kamera takhle
taky nenaběhne.

Červená LED, která blikne jednou za vteřinu, je nejspíš nabíjecí čip, který si stěžuje na chybějící
baterii, a o firmwaru nic neříká ([hardware.cs.md](hardware.cs.md#loose-ends)).

## Pravidla, která platila po celou dobu

- Funkční kamera je jen ke čtení: žádné nahrávání přes AmbaUSB, žádné `t drv nand ...` na její
  konzoli.
- Dokud je funkční kamera připojená v USB režimu, na tlačítko nahrávání v AmbaUSB se nesahá.
- Do nefunkční kamery se nahrává jen jako vědomý, dohodnutý krok, nikdy jako vedlejší účinek
  skriptu.
- Rutiny zavaděče pro mazání a zápis se ze stubu nikdy nevolají.
