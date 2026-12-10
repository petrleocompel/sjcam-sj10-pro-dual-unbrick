# Režim USB webkamery

English: [usb-webcam.md](usb-webcam.md)

Firmware obsahuje režim USB Video Class (UVC), který sám od sebe nefunguje. Se skriptem na SD kartě
se z kamery stane webkamera: 1080p při 30 sn./s, napájená stejným USB kabelem, bez baterie.

- Hotový skript: [sdcard/webcam](../sdcard/webcam/)
- Generátor a testovací nástroje: [tools/webcam](../tools/webcam/)

**Jen pro firmware V0.2.5 (2023.04.21).** Všechny adresy níže pocházejí z obrazu `sys` této verze
(ARM32, adresa načtení `0x20000`).

## Stav

| | |
|---|---|
| Asi 20 s po zapnutí se na USB ohlásí jako `4255:00bf` „Amba Video Class H264“ | Ověřeno, jeden kus |
| 848×480, 1280×720, 1920×1080 při 30 sn./s na macOS (ffmpeg/AVFoundation a malý test nad AVFoundation) | Ověřeno |
| Výchozí volba systému na macOS dá 1920×1080 a snímky chodí; přenos jde otevřít opakovaně | Ověřeno |
| Běží bez baterie, jen z USB napájení | Ověřeno |
| 3840×2160 | Nespolehlivé: v jednom testu snímky chodily, v druhém žádné |
| 2880×2160 | Nezkoušeno |
| Počítače s Windows a Linuxem | Nezkoušeno |
| Vydrží nastavení UVC i bez skriptu? | Neověřeno (při vypnutí vytažením kabelu nejspíš ne) |
| Chování při nahrávání; čekání kratší než 15 s | Neověřeno |

V režimu webkamery počítač SD kartu nevidí. V běžném režimu ano (`070a:4026`).

## Použití

Zkopíruj `sdcard/webcam/autoexec.ash` do kořene karty, vlož kartu, připoj kameru k počítači, zapni
ji a počkej asi 20 vteřin. Zpět se dostaneš smazáním souboru z karty.

## Proč nestačí skript na jeden řádek

Firmware má testovací příkaz `t app test uvc 1`. Sám o sobě neudělá nic viditelného. Zjistit proč
dalo nejvíc práce. Jsou tu tři samostatné překážky.

### 1. Příkaz jen změní nastavení

`t app test uvc 1` zapíše do nastavení „USB režim“ hodnotu 3. Hodnoty jsou 0 = velkokapacitní
úložiště, 2 = jen nabíjení, 3 = UVC, 4 = „simple“. Nastavení má ve firmwaru i obsluhu pro menu
(`usb_mode_sel_set`); co pro něj menu kamery nabízí, se nezaznamenalo.

Na nastavení se firmware podívá jen ve chvíli, kdy kamera zpracovává připojení USB.

### 2. Zpráva o připojení USB přijde, když je aplikace zaneprázdněná

Když se na USB zjistí počítač, proběhne stavový automat (na `0x82130`): detekce nabíječky → zpráva
`0xF00103C8` → obsluha 222 → stav 5 → zpráva `0xF0010399` → obsluha 74
(`rec_connected_cam_usb_connect`, na `0x38514`).

Obsluha 74 pokračuje jen tehdy, když je aplikace „připravená a nezaneprázdněná“:
`(GFlags & 0x14) == 4`, kde GFlags je slovo na `0x69f3fc`. Jenže 4,3 s po startu aplikace spustí
vlastní živý náhled (pro stranu RTSP/WiFi), tím se nastaví stav zaneprázdnění (GFlags = `0x17`),
a zpráva o připojení USB dorazí v čase 4,6 s. Zahodí se.

Pro USB režim 0 (velkokapacitní úložiště) si s tím firmware poradí sám: nejdřív zastaví živý náhled
(obsluha 92 s příznakem `0x40000`). U režimů 2 a 3 tenhle krok chybí.

Zastavit živý náhled ručně nepomůže: zpráva `0xF0FF0138` (obsluha 92, „VfStop“) ho zastaví
a o 0,35 s později ho aplikace spustí znovu.

**Co funguje:** přímo vynulovat bit zaneprázdnění a hned poslat zprávu o připojení znovu.

```
writel 0x69f3fc 0x7
t app msg 0xF0010399 0 0
```

Obsluha 74 pak uvidí režim 3 a zavolá `0xdcda8`, což spustí třídu UVC. Kamera se ohlásí jako video
zařízení.

Skript před těmito dvěma řádky čeká 15 s, aby byl start u konce a stav aplikace ustálený.

### 3. Kamera nabízí MJPEG, ale neumí ho posílat

V tuhle chvíli se kamera ohlásí a nabízí dva formáty: MJPEG (index formátu 1) a H.264 typu
frame-based (index 2), každý v 848×480, 1280×720, 1920×1080 a větších rozměrech. Počítač, který si
vybere H.264, obraz dostane. Počítač, který si vybere MJPEG, nedostane nic: `AppUvcd_EncodeStart`
(na `0xdc750`) vypíše „Not support for MJPEG!“ a žádná data nepošle.

macOS vybírá MJPEG svou výchozí předvolbou snímání, takže FaceTime a Photo Booth zůstaly bez obrazu.
ffmpeg snímky v 720p a 1080p dostal už v téhle fázi: žádal pixelový formát `uyvy422`, a právě tak
se formát H.264 hlásí. (V AVFoundation se formát MJPEG ukazuje jako `420v` a H.264 jako `2vuy`; jsou
to pixelové formáty dekódovaných snímků.)

**Co funguje:** odstranit MJPEG z deskriptoru dřív, než se třída UVC spustí. Tabulka deskriptorů pro
high-speed leží v RAM na `0x158b968` a její délka (`0x25c`) je uložená na `0x158be88`. Skript ji
přepíše verzí, ve které

- chybí deskriptor formátu MJPEG i jeho deskriptory snímků,
- vstupní hlavička VideoStreaming uvádí jeden formát místo dvou,
- H.264 je přečíslovaný na index formátu 1 a jeho výchozí index snímku ukazuje na 1920×1080,
- tři pole s délkou (konfigurace, VideoControl, VideoStreaming) jsou přepočítaná.

Nová tabulka má `0x19c` bajtů. Odtud se bere těch 97 řádků `writel 0x158b…`; generuje je
`tools/webcam/mk_uvc_script.py` z obrazu firmwaru, takže skript obsahuje jen bajty, které už ve tvé
kameře jsou, plus úpravy uvedené výše.

Po téhle změně dá výchozí volba systému na macOS `2vuy` 1920×1080 a snímky chodí.

Rozměry snímků v upraveném deskriptoru jsou 848×480, 1280×720, 1920×1080, 2880×2160 a 3840×2160.

## Skript řádek po řádku

```
t app test uvc 1                 USB mode setting := UVC
writel 0x158b984 0x01800209      ┐
...                              │ new descriptor table, word by word (96 lines)
writel 0x158bb00 0x00020002      ┘
writel 0x158be88 0x19c           new table length
sleep 15000                      15 s: let the boot finish
writel 0x69f3fc 0x7              clear the application's busy flag
t app msg 0xF0010399 0 0         re-send "USB connected"
```

Poznámky nejsou součástí souboru; není známo, že by shell přijímal komentáře.

Na pořadí záleží: deskriptor musí být upravený dřív, než se třída UVC spustí, a příznak se musí
vynulovat těsně před zprávou, protože aplikace si ho sama zase nastaví.

## Kontrola a ladění

- `tools/webcam/uvc_desc` vypíše deskriptor, který kamera doopravdy předkládá. Se skriptem je v něm
  jeden deskriptor formátu (`24 10`, frame-based, GUID začínající na `H264`) a pět deskriptorů
  snímků.
- `tools/webcam/camtest` vypíše formáty, které vidí macOS, a počítá snímky.
- S ffmpeg na macOS (index a název zařízení závisí na tvém systému):

  ```sh
  ffmpeg -f avfoundation -list_devices true -i ""
  ffmpeg -f avfoundation -framerate 30 -video_size 1920x1080 -i "Amba Video Class" -t 5 -f null -
  ```

  Druhý řádek je sestavený zpětně podle záznamů z testů, které ukazují název vstupu a stálých
  30 sn./s při 1920×1080; přesné použité volby se neuložily.
- `sdcard/webcam/autoexec-diag.ash` navíc uloží na kartu výpis RTOS a upravený deskriptor
  ([sd-card-scripting.cs.md](sd-card-scripting.cs.md#getting-the-rtos-log-without-a-serial-port)).
  Ve výpisu hledej řádek `Received msg: 0xF0010399` a hlášky `[UVCD]`.

## Otevřené otázky

- Proč 3840×2160 jednou fungovalo a podruhé ne.
- Jestli se režim 3 ukládá natrvalo. Pokud ano, kamera bez skriptu by se nejspíš na USB neukázala
  vůbec, jako při prvních pokusech se samotným příkazem (zpráva o připojení se zahodí, jak je
  popsáno výše). Pro ten případ vrací nastavení zpět `back-to-storage.ash`.
- Firmware CT/RTL se nezkoumal. Mechanismus může být stejný; adresy určitě ne.
