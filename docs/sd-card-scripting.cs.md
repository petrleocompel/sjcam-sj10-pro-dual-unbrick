# Skriptování z SD karty (autoexec.ash)

English: [sd-card-scripting.md](sd-card-scripting.md)

RTOS kamery při startu hledá v kořeni microSD karty soubor `autoexec.ash` a spouští ho řádek po
řádku ve svém příkazovém shellu. Je to standardní ladicí mechanismus kamer postavených na čipech
Ambarella a na SJ10 Pro je otevřený. Dává přístup k paměti RTOS, k frontě zpráv aplikace a přes
volání RPC i k shellu na straně Linuxu.

Všechno níže bylo pozorováno na firmwaru V0.2.5 (2023.04.21). Adresy v paměti platí jen pro tuto
verzi.

## Základy

- Obyčejný textový soubor, jeden příkaz na řádek, v kořenovém adresáři karty. Soubory projektu mají
  unixové konce řádků.
- Skript se spouští brzy, když kamera ještě startuje. Než začneš mluvit s aplikací, počkej.
- Aby se přestal spouštět, smaž soubor ve čtečce karet. V režimu webkamery počítač kartu přes
  kameru nevidí.
- Na straně RTOS je karta disk `c:` (`c:\file.bin`). Na straně Linuxu je stejná karta připojená
  v `/tmp/SD0`.

## Použité příkazy

| Příkaz | Význam |
|---|---|
| `sleep N` | Čeká N **milisekund**. Ne sekund: `sleep 15` skončí dřív, než si toho všimneš |
| `readl ADDR` | Přečte 32bitové slovo |
| `writel ADDR VALUE` | Zapíše 32bitové slovo do RAM |
| `savebin c:\FILE ADDR l LENGTH` | Uloží rozsah paměti na kartu |
| `saveimage c:\FILE ADDR l LENGTH` | Objevil se v jednom z prvních skriptů se stejnými argumenty; dál se nezkoumal |
| `t app test uvc 1` / `0` | Přepne nastavení „USB režim“ na UVC / zpět na velkokapacitní úložiště ([usb-webcam.cs.md](usb-webcam.cs.md)) |
| `t app msg MSG P1 P2` | Pošle zprávu aplikaci kamery; čísla desítkově nebo šestnáctkově |
| `t app jack`, `t app key` | Existují; nepoužily se a nezkoumaly se |
| `t ipc rpc clnt exec2 'COMMAND'` | Spustí shellový příkaz na straně Linuxu |
| `dmesg rtos` | Vytiskne výpis RTOS, ale jen na UART |

`dmesg` se sám popisuje takhle:

```
Usage: dmesg [rtos|dsp|rtos_prefix] [on|off] - Print or control the kernel/dsp ring buffer
       dmesg [rtos|dsp] [-[num lines]|all] - Print ths last or all debug messages
```

Přesměrovat jeho výstup do souboru na kartě se nepodařilo. Jak to obejít, je popsáno níže.

**Nikdy nepoužívej `t drv nand ...`.** Tyhle příkazy pracují přímo s flash.

## Časování

Časové značky ve výpisu RTOS jsou milisekundy od startu. Několik opěrných bodů z jednoho startu se
skriptem pro webkameru:

| Čas | Událost |
|---|---|
| 0,45 s | Inicializován USB zásobník zařízení |
| 1,96 s | Proveden `t app test uvc 1` (první řádek skriptu) |
| 4,3 s | Aplikace spouští svůj živý náhled |
| 4,6 s | Aplikace dostává zprávu „USB připojeno“ |

První řádek skriptu tedy běží asi dvě vteřiny po zapnutí a všechno, co míří na aplikaci, by mělo
počkat, až aplikace poběží. Skript pro webkameru čeká 15 s, o čemž se ví, že stačí; kratší čekání
se nezkoušelo.

## Spouštění linuxových příkazů

```
t ipc rpc clnt exec2 'sh /tmp/SD0/dump.sh'
```

spustí příkaz v linuxovém systému (BusyBox) s oprávněními, která stačí na čtení zařízení flash.
Cokoli delšího než jeden řádek dej do shellového skriptu na kartě. Fakta o tomto prostředí,
z funkční kamery:

- Kořenový souborový systém: squashfs jen pro čtení. Zapisovat lze do `/tmp`, `/run`, `/pref` (vše
  tmpfs) a na kartu.
- Oddíly flash jsou `/dev/mtd0` … `/dev/mtd11` ([rozložení](boot-chain-and-nand.cs.md#nand-layout)).
- Úspěšně se použily `dd`, `md5sum`, `dmesg`, `lsmod` a `df`.
- Jestli volání čeká na dokončení příkazu, se neověřovalo. Zdejší skripty na to nespoléhají: chrání
  se zámkovým souborem v `/tmp`, takže opakované volání neudělá nic.

Kdy přesně je Linux připravený volání přijmout, se neměřilo. Záloha v projektu běžela se skriptem,
jehož čekání byla omylem dlouhá jen milisekundy, a stejně fungovala; zveřejněný
[zálohovací skript](../sdcard/backup/) místo toho čeká 30 s a v této podobě se znovu nespouštěl.

<a id="reaching-rtos-memory-from-linux"></a>
## Přístup k paměti RTOS z Linuxu

Strana Linuxu může paměť RTOS číst i do ní zapisovat přes `/dev/mem`, na stejných adresách, jaké
používá shell RTOS. BusyBox má `devmem`:

```sh
devmem 0x69f3fc 32          # read a word (here: the application's flag word)
devmem 0x42544bc 32 0       # write a word (here: the auto power-off idle counter)
```

Ověřilo se to přečtením známých slov kódu z obrazu `sys` a slova s příznaky. Běžící kamera se díky
tomu dá zkoumat přes telnet, bez výměny karty kvůli každému pokusu, a linuxový skript může měnit
stav RTOS za běhu kamery; skript pro IP kameru toho využívá, aby se kamera nevypínala
([ip-camera.cs.md](ip-camera.cs.md#auto-power-off-without-a-battery)). Skript, který zapisuje, by
měl nejdřív porovnat několik slov kódu s hodnotami firmwaru, pro který byl napsán, tak jak to dělá
tento skript.

Stejným způsobem jde uložit buffer výpisu RTOS, kdykoli a opakovaně:

```sh
devmem 0x18e0580 32                                            # write position; changes when the RTOS logs
dd if=/dev/mem of=/tmp/SD0/rtos.bin bs=4096 skip=16401 count=65   # the buffer starts at offset 0xc4c of the file
```

Nečinný RTOS do svého výpisu nic nezapisuje, takže když jednou za vteřinu zkontroluješ pozici zápisu
a při změně uložíš, zaznamenáš události jako vypnutí ve chvíli, kdy nastanou.

## Webový server ukazuje kartu

Na straně Linuxu běží webový server (`cherokee`) na portu 80 a `/var/www/DCIM` je kořen SD karty.
Jakmile je kamera v síti, `http://<address>/DCIM/<file>` vrátí jakýkoli soubor z karty. Hodí se to
na stahování záznamů z běžící kamery, ale zpřístupňuje to i všechno ostatní na kartě, například
soubor s heslem k WiFi. Skript pro IP kameru server ve výchozím nastavení zastavuje.

<a id="getting-the-rtos-log-without-a-serial-port"></a>
## Jak získat výpis RTOS bez sériového portu

RTOS si drží výpis v kruhovém bufferu v RAM. Ulož buffer a strukturu, která drží jeho pozici zápisu,
a pak je dekóduj na počítači:

```
savebin c:\prctl1.bin 0x18dffa0 l 0x608
savebin c:\rtoslog1.bin 0x4011c4c l 0x40000
```

```sh
python3 tools/analysis/declog.py /path/to/copied/files 1      # writes log1.flat.txt
```

- Buffer: `0x40000` bajtů na `0x4011c4c`.
- Pozice zápisu: slovo na offsetu `0x5e0` bloku uloženého od `0x18dffa0`.
- `declog.py` buffer rozvine, pokud se už přetočil, odstraní kódy barev a před každý řádek dá
  časovou značku.

Dekódované řádky vypadají takhle:

```
00000448 [USBD] USBX version : 2015 Ambarella Device Stack 1.1
00001962 Usage: t app test uvc on/off [on: 1/ off :0]
00001962 UVC on!
00004612 [App - Connected] <OnMessage> Received msg: 0xF0010399 (param1 = 0x0 / param2 = 0x0)
```

Jakmile se používá WiFi, může výpis obsahovat názvy sítí a adresy. Než ho budeš sdílet, přečti si
ho.

`sdcard/webcam/autoexec-diag.ash` ukazuje postup: udělat pokus, `sleep 45000`, pak uložit. Ukládá se
minutu po startu, kdy je kamera v klidu.

## Co se cestou pokazilo

- **Sekundy versus milisekundy.** První skripty počítaly se sekundami.
- **Velká ukládání při startu kameru zaseknou.** Skripty, které hned na začátku ukládaly velké bloky
  paměti, funkční kameru zasekly. Z karty byly odstraněny. Který řádek za to mohl, se nedohledávalo.
  Pozdější ukládání, jako výše, potíže nedělalo.
- **Zprávy poslané příliš brzy se zahodí.** Podrobný příklad je na stránce o webkameře.
- **`autoexec.ash` nejde za běhu kamery nahradit z Linuxu.** Zkopírování nového souboru přes něj
  selže s chybou „File exists“. Ostatní soubory na kartě nahradit jdou.
- **Soubor se záznamem, který zůstává otevřený, se ztratí.** Po skriptu, jehož výstup byl po celou
  dobu běhu přesměrovaný do jednoho souboru na kartě, zůstal po výpadku napájení soubor o 0 bajtech.
  Zapisuj raději po částech (`>> file`).
- **Nastavení provedená v menu nemusí přežít.** Kamera bez baterie se vypíná odpojením napájení;
  nastavení automatického vypnutí bylo po dalším startu zpátky na staré hodnotě.

## Pravidla

- Žádné `t drv nand ...`.
- Žádné zápisy do flash ze skriptu na kameře, kterou si chceš nechat. `writel` do RAM po vypnutí
  a zapnutí zmizí; právě proto je bezpečné tyhle skripty zkoušet.
- Každá adresa tady platí pro V0.2.5. Na jiném firmwaru trefí `writel` nesouvisející paměť.
