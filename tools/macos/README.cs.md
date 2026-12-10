# Pomůcky pro macOS

English: [README.md](README.md)

Shellové skripty, které sledují sběrnici USB přes `ioreg`. Všechny tři jen čtou: prohlížejí registr
zařízení (I/O registry) a žádné zařízení nikdy neotevřou. Jen pro macOS. Krátká hlášení říkají
nahlas příkazem `say`.

| Soubor | Použití | K čemu je |
|---|---|---|
| `usb-monitor.sh` | `./usb-monitor.sh` | Běží do stisku Ctrl+C a ohlásí každé nové USB zařízení. Když se objeví zařízení s ID výrobce `4255`, řekne „Ambarella found“; to je chvíle, kdy při vstupu do USB režimu boot ROM pustit sponku. |
| `guard.sh` | spouští se vedle AmbaUSB | Dokud běží AmbaUSB, zapisuje, který proces má které USB zařízení otevřené, a nahlas varuje, když na některé sáhne jiný program. Boot ROM přestala odpovídat pokaždé, když se to stalo. |
| `usbwatch.sh` | `./usbwatch.sh LOGFILE` | Zapisuje každou změnu seznamu USB zařízení a skončí 20 s (`SETTLE=`) po tom, co se objevilo nové zařízení. Sloužil ke zjištění, jako co se kamera po startu na USB ohlásí. |

Spuštění AmbaUSB se záznamem relace a s hlídacím skriptem, jak se to dělalo při každém pokusu
o nahrání (`N` je číslo běhu podle tebe, `LOGDIR` libovolná složka mimo repozitář):

```sh
(/bin/sleep 4; ./guard.sh >> "$LOGDIR/guardN.log" 2>&1) &
exec script -q "$LOGDIR/ambausb-runN.log" /Applications/AmbaUSB.app/Contents/MacOS/AmbaUSB
```

Záznam AmbaUSB je jediné místo, kde se ukáže výsledek zápisu do flash; viz
[docs/unbricking.cs.md](../../docs/unbricking.cs.md).
