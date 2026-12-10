# Nástroje pro webkameru

English: [README.md](README.md)

Nástroje kolem režimu USB webkamery. Hotový skript na SD kartu je v
[sdcard/webcam](../../sdcard/webcam/); vysvětlení je v
[docs/usb-webcam.cs.md](../../docs/usb-webcam.cs.md).

| Soubor | Co dělá | Vliv na kameru |
|---|---|---|
| `mk_uvc_script.py` | Vygeneruje `autoexec.ash` (a s `--diag` diagnostickou variantu) z obrazu `sys` verze V0.2.5. Jakýkoli jiný obraz odmítne. | Žádný (pracuje se soubory) |
| `uvc_desc.c` | Vypíše konfigurační deskriptor kamery v režimu webkamery, včetně deskriptorů specifických pro třídu UVC. | Jen čte (požadavky na deskriptor) |
| `camtest.swift` | Vypíše formáty, které macOS pro kameru nabízí, a spočítá doručené snímky pro zvolený formát nebo pro výchozí volbu systému. | Otevře obraz z kamery, jako každá aplikace pro kameru |
| `uvc_collect.sh` | Během pokusu zapisuje změny na USB a potom zkopíruje diagnostické soubory z SD karty. | Na USB jen čte; čte kartu |
| `uvc_deploy_and_test.sh` | Jedno celé kolo testu: dá skript na kartu, počká na webkameru, uloží výpis deskriptoru a formátů, dvakrát otestuje výchozí volbu systému. | **Zapisuje na svazek SD karty a maže na něm staré diagnostické soubory.** Otevře obraz z kamery. |

## Překlad

```sh
brew install libusb     # for uvc_desc
make                    # uvc_desc and camtest
```

Předpoklady: libusb z Homebrew na macOS s Apple Silicon (jinak nastav `LIBUSB_PREFIX=` nebo
`LIBUSB_CFLAGS=`/`LIBUSB_LIBS=`) a `swiftc` z Xcode nebo z Command Line Tools. `camtest` a oba
shellové skripty jsou jen pro macOS. Při prvním spuštění si `camtest` řekne o povolení přístupu ke
kameře pro tvůj terminál.

## Nové vygenerování skriptu na SD kartu

```sh
python3 ../service-elf/fwsplit.py SJ10PRO_Dual_FWUPDATE.bin fw/
python3 mk_uvc_script.py fw/sys.bin autoexec.ash
python3 mk_uvc_script.py fw/sys.bin autoexec-diag.ash --diag
```

Oba výstupy jsou bajt po bajtu shodné se soubory v `sdcard/webcam/`, takže tohle potřebuješ, jen
když chceš něco změnit: jiné výchozí rozlišení (`bDefaultFrameIndex`), kratší čekání nebo víc
diagnostiky.

## Kontrola kamery

```sh
./uvc_desc                 # descriptor of 4255:00bf
./camtest                  # format list
./camtest 2 5              # open format 2 for 5 s and count frames
./camtest 0 7 default      # let the system choose, count frames for 7 s
```

Se zveřejněným skriptem nabídl macOS tyhle formáty (`camtest` bez argumentů). H.264 se ukazuje pod
FourCC `2vuy`, protože ho systém dekóduje dřív, než snímky předá aplikacím:

| Index | FourCC | Rozlišení | Sn./s |
|---|---|---|---|
| 0 | `2vuy` | 848×480 | 30, 25, 20, 15, 10, 5 |
| 1 | `2vuy` | 1280×720 | 30, 25, 20, 15, 10, 5 |
| 2 | `2vuy` | 1920×1080 (ve výchozím stavu aktivní) | 30, 25, 20, 15, 10, 5 |
| 3 | `2vuy` | 2880×2160 | 30 |
| 4 | `2vuy` | 3840×2160 | 30 |
