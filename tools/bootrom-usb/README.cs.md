# Nástroje pro USB režim boot ROM

English: [README.md](README.md)

Malé programy nad libusb, které komunikují s boot ROM čipu Ambarella H22, když je kamera ve svém
USB režimu (`4255:0010`, název produktu „H2“). Protokol je popsaný v
[docs/boot-rom-usb-mode.cs.md](../../docs/boot-rom-usb-mode.cs.md).

**Každý program tady komunikuje s kamerou.** Než některý spustíš, zavři AmbaUSB a všechno ostatní,
co může otevírat USB zařízení. V tomhle projektu přestala ROM odpovídat, jakmile na zařízení sáhl
druhý program, a jediná cesta zpět byla kameru odpojit a vstoupit do USB režimu znovu.

## Překlad

```sh
brew install libusb      # once
make                     # builds all five tools
```

Makefile počítá s libusb z Homebrew na macOS s Apple Silicon (`/opt/homebrew`). To je jediná
sestava, na které se tyhle nástroje překládaly a používaly. Jinde:

```sh
make LIBUSB_PREFIX=/usr/local                                   # Intel Mac with Homebrew
make LIBUSB_CFLAGS="$(pkg-config --cflags libusb-1.0)" LIBUSB_LIBS="$(pkg-config --libs libusb-1.0)"
```

Na Linuxu by měl fungovat druhý tvar, ale nikdy se to nezkoušelo.

## Soubory

| Soubor | Co dělá | Vliv na kameru |
|---|---|---|
| `amba_alive.c` | Pošle dva standardní USB požadavky (get device descriptor, get status), aby zjistil, jestli zařízení vůbec ještě odpovídá. | Jen čte |
| `amba_rd.c` | `amba_rd ADDR...` přečte přes ROM jedno 32bitové slovo z každé adresy. | Jen čte |
| `amba_iomux_rd.c` | Vypíše registry přepínání funkcí pinů (pin-mux) a GPIO. | Jen čte |
| `amba_exec.c` | Obecný nástroj: přehraje inicializační skript DRAM, čte a zapisuje slova, nahraje soubor do RAM, uloží výpis RAM do souboru, skočí na adresu. | **Mění RAM a registry, spouští kód.** Na flash sám od sebe nesahá. |
| `amba_nandid.c` | Přečte registr strapovacích pinů a registry řadiče NAND, nastaví piny NAND a přímým zápisem do registrů řadiče vyšle NAND RESET a READ ID. | **Zapisuje do registrů periferií.** Obsah flash se nezapisuje. Viz poznámka níže. |

### amba_exec

Příkazy se zpracují v zadaném pořadí, v jednom volání jich může být několik:

```
ads FILE            replay a DRAM init script (lines: write A,V / usleep N / poll A,MASK,VALUE)
r ADDR [N]          read N 32-bit words
w ADDR VAL          write one 32-bit word
load ADDR FILE      write a binary file to memory, word by word
dump ADDR LEN FILE  read memory into a file, word by word
jump ADDR           start execution at ADDR
sleep MS
```

Příklad (to, co `tools/stub/run_cam.sh` dělá jako první): zkontrolovat, že ROM odpovídá,
inicializovat DRAM skriptem z nástroje výrobce a prokázat, že RAM funguje.

```sh
./amba_exec r 0xec170034 1
./amba_exec ads /path/to/h22_lpddr3_456MHz.ads w 0x10000000 0x12345678 r 0x10000000 1
```

`load` a `dump` přenášejí jedno slovo na jeden řídicí přenos USB. Inicializace DRAM spolu
s nahráním 152kB kopie zavaděče a stubu trvala asi 20 s, stažení 2,5 MB asi pět a půl minuty.

`w`, `load` a `jump` dokážou všechno, co dokáže SoC, včetně ovládání řadiče NAND. Nástroj nemá
žádnou pojistku. Než ho namíříš na registry nebo kód, které sis nezkontroloval, přečti si
bezpečnostní pravidla níže.

### amba_nandid: ID čipu NAND nezjistil

Čtení registru strapovacích pinů a dalších registrů na začátku `amba_nandid` je užitečné (registr
strapovacích pinů `0xec170034` měl na obou kamerách hodnotu `0x400f841e`). Sekvence READ ID na
konci vrátila v každém zaznamenaném běhu `00 00 00 00 00`: šťourat do registrů řadiče z počítače
nestačilo. ID čipu NAND se nakonec přečetlo tak, že stub spustil vlastní rutinu zavaděče
([tools/stub](../stub/), stupeň 1). Soubor tu zůstává, protože posloupnost operací s registry
dokládá, co se zkoušelo.

## Bezpečnostní pravidla

- Funkční kamera je jen ke čtení. Používej na ní `amba_alive`, `amba_rd`, `amba_iomux_rd`
  a `amba_exec` jen s neupravenými skripty z `tools/stub` (které do flash nikdy nezapisují).
- Rutiny zavaděče pro mazání (`0x1890`) a zápis (`0x1ba8`) nikdy nevolej, ani ze stubu, ani ručně
  příkazem `jump`. (Offsety v zavaděči V0.2.5 načteném na `0x10000000`.)
- Neposílej USB požadavky, dokud ještě běží kód, který jsi spustil příkazem `jump`.
- Když ROM přestane odpovídat, odpoj kameru a vstup do USB režimu znovu. Nic jiného nepomohlo.
