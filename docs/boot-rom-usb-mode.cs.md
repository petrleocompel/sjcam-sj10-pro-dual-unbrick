# USB režim boot ROM

English: [boot-rom-usb-mode.md](boot-rom-usb-mode.md)

Ambarella H22 má boot ROM, která místo startu z flash umí komunikovat přes USB. Funguje i na kameře,
jejíž obsah flash je zničený, a je tak cestou zpět z nefunkčního stavu. Funguje i na zdravé kameře
a nic na ní nezmění, dokud jen čteš.

## Vstup do režimu

1. Vyndej baterii.
2. Podívej se do prostoru pro baterii. U vnějšího okraje kamery jsou dva malé otvory vedle sebe. Na
   dně každého otvoru je kontakt; nad ním je okraj kovového plechu.
3. Ohni kancelářskou sponku do tvaru U tak, aby se její dva konce vešly do obou otvorů. Zasuň ji
   a nakloň k sobě, aby se konce dotýkaly obou kontaktů **a přitom se nedotýkaly kovového plechu**.
4. Drž kontakty zkratované a přitom zapoj USB kabel do počítače.
5. Jakmile počítač zařízení uvidí, sponku pusť. Kabel nech zapojený.

`tools/macos/usb-monitor.sh` ohlásí okamžik, kdy se zařízení objeví.

Kamera se na USB ohlásí jako:

```
VID:PID       4255:0010
Manufacturer  Amba
Product       H2
Serial        123456789ABC      (a fixed string, not the camera's serial number)
Endpoints     0x01 bulk OUT, 0x81 bulk IN, high speed
```

Režim opustíš odpojením kabelu.

Fotky kontaktů existují v komunitách majitelů; tady žádné nejsou, protože jejich původ a licence
nejsou známé.

## Protokol

ROM implementuje dva vendor požadavky na řídicím endpointu. Všechny hodnoty jsou little-endian.

| Operace | bmRequestType | bRequest | wValue | wIndex | Data |
|---|---|---|---|---|---|
| Čtení 32bitového slova | `0xC0` (vendor, IN) | 0 | bity adresy 31–16 | bity adresy 15–0 | vrátí se 4 bajty |
| Příkaz | `0x40` (vendor, OUT) | 0 | 0 | 0 | 12 bajtů: `command`, `address`, `data` |

Příkazy:

| `command` | Význam |
|---|---|
| `0x30000000` | Zapíše `data` na `address` |
| `0x00010000` | Zavolá kód na `address`. ROM používá `blr`, takže se kód může vrátit do ROM a USB spojení vydrží |

Nic dalšího nástroje v tomto repozitáři nepoužívají. Čtení, zápis a volání stačí k inicializaci DRAM,
nahrání kódu a jeho spuštění. `tools/bootrom-usb/amba_exec.c` je úplný klient na méně než 80 řádcích.
AmbaUSB od výrobce navíc posílá data přes bulk (nahrává tak vlastní zavaděč); tahle část protokolu se
nezkoumala.

Co ROM dělá s jinými požadavky, se zkoušelo jen krátce a tady to popsané není.

## Stav stroje v tomto režimu

- Procesor vykonává ROM v AArch64 na úrovni EL3.
- DRAM **není** inicializovaná. Než se dá RAM použít, musí se řadič DDR nastavit posloupností zápisů
  do registrů ze souboru `h22_lpddr3_456MHz.ads` z nástroje výrobce (45 zápisů do registrů a čekání).
  `amba_exec ads FILE` ji přehraje. Rychlá kontrola, že to zabralo: zapiš slovo na `0x10000000`
  a přečti ho zpátky.
- Řadič NAND není nastavený. ROM nenabízí žádný přístup k flash.
- Registr strapovacích pinů je na `0xec170034` (na této kameře `0x400f841e`).
- Vlastní čekací smyčka ROM závisí na časovači, který řídí `0xec170258`. Kód, který tento časovač
  zastaví a pak se vrátí, nechá ROM viset v jejím příštím čekání.

## Na co si dát pozor

- **Na zařízení smí sahat jen jeden program.** Když ho otevřel nebo se ho dotazoval jiný program, ROM
  přestala odpovídat na vendor požadavky. Standardní požadavky jako GET_STATUS fungovaly dál, takže
  zařízení vypadalo živě. Programy, které tady bylo potřeba zavřít: Wattson, Helium a `adb`. Zavři
  všechno, co USB zařízení vyjmenovává nebo se jich opakovaně dotazuje. `tools/macos/guard.sh` hlídá
  vetřelce, zatímco běží AmbaUSB.
- **ROM, která zmlkla, už mlčí dál.** Pomohlo jedině odpojit kabel, znovu zkratovat kontakty
  a zapojit.
- **Nemluv, dokud tvůj kód běží.** Po `jump` nic neposílej, dokud se kód nevrátí. Skripty místo
  dotazování čekají pevně danou dobu.
- **Přenosy po jednom slově jsou pomalé.** Přečtení prvních 2,5 MB flash z RAM trvá pět až šest
  minut.

## Co následuje: zavaděč AmbaUSB

Když AmbaUSB nahrává do flash, nejdřív inicializuje DRAM, nahraje do RAM vlastní zavaděč a spustí ho.
Kamera pak zmizí ze sběrnice a vrátí se jako `4255:0001` „Ambarella USB generic class“. Odtud nástroj
nahraje servisní ELF, který obsahuje zapisovací program a obrazy. Viz
[unbricking.cs.md](unbricking.cs.md).

## Bezpečnost

Čtení je neškodné. Zápis do registrů a spouštění kódu ne: stejnými třemi primitivy se dá ovládat
řadič NAND.

- Funkční kameru používej jen ke čtení.
- Když je v tomto režimu připojená funkční kamera, neklikej v AmbaUSB na tlačítko nahrávání (šipku).
  Zapisovací program před zápisem smaže celou flash.
- Nikdy nevolej rutiny zavaděče pro mazání a zápis (`0x1890` a `0x1ba8` v zavaděči V0.2.5 načteném
  na `0x10000000`).
