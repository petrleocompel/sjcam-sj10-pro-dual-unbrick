# SJ10 Pro Dual Screen jako USB webkamera (firmware V0.2.5)

English: [README.md](README.md)

Zkopíruj `autoexec.ash` do kořene microSD karty, vlož kartu, připoj kameru k počítači a zapni ji.
Asi 20 vteřin po zapnutí se přihlásí jako webkamera se jménem „Amba Video Class H264“
(USB `4255:00bf`).

Ověřeno na jedné kameře s počítačem s macOS: 848×480, 1280×720 a 1920×1080 při 30 sn./s, v provozu
bez baterie na napájení z USB. Výchozí volba systému (to, co používají FaceTime a Photo Booth) je
1920×1080. S Windows a Linuxem se to nezkoušelo.

**Jen pro V0.2.5 (2023.04.21).** Adresy a číslo zprávy pocházejí z rozboru právě tohoto firmwaru.
Na jiné verzi skript zapisuje do paměti, která s tím nesouvisí.

## Soubory

| Soubor | Účel |
|---|---|
| `autoexec.ash` | Skript pro webkameru |
| `autoexec-diag.ash` | Totéž a navíc: 45 s po startu UVC uloží na kartu výpis RTOS (`rtoslog1.bin`, `prctl1.bin`) a upravený deskriptor (`desc1.bin`). Abys ho použil, přejmenuj ho na `autoexec.ash`. Výpis dekóduj nástrojem `tools/analysis/declog.py`. |
| `back-to-storage.ash` | Jeden řádek, `t app test uvc 0`: vrátí USB režim zpět na velkokapacitní úložiště. Je potřeba, jen když se kamera po odstranění skriptu pro webkameru nevrátí jako úložné zařízení. |

## Co skript dělá

1. `t app test uvc 1` nastaví ve firmwaru volbu „USB režim“ na webkameru (hodnota 3).
2. 97 × `writel 0x158b…` přepíše v RAM seznam formátů videa (USB deskriptor) tak, aby kamera
   nabízela jen H.264. Firmware ohlašuje i MJPEG, ale neumí ho posílat, a FaceTime, Photo Booth
   a další si MJPEG vybírají jako výchozí. Po úpravě je výchozí rozlišení 1920×1080.
3. `sleep 15000` počká 15 s (příkaz počítá milisekundy), než kamera dokončí start a spustí vlastní
   živý náhled pro WiFi.
4. `writel 0x69f3fc 0x7` shodí v RAM příznak „zaneprázdněno“ hlavní aplikace. Bez toho kamera
   následující požadavek zahodí.
5. `t app msg 0xF0010399 0 0` pošle zprávu „USB připojeno“; kamera spustí ovladač videa.

Důvody jednotlivých kroků jsou v [docs/usb-webcam.cs.md](../../docs/usb-webcam.cs.md). Oba skripty
generuje `tools/webcam/mk_uvc_script.py`.

## Dobré vědět

- Do flash se nic nezapisuje. Smaž `autoexec.ash` z karty a kamera se chová jako dřív
  (velkokapacitní úložiště). Pokud ne, nastartuj ji jednou se souborem `back-to-storage.ash`
  přejmenovaným na `autoexec.ash`.
- V režimu webkamery počítač kartu nevidí. Soubory na ní měň ve čtečce karet.
- 3840×2160 při jednom testu snímky dodávalo a při jiném žádné. 2880×2160 se nezkoušelo.
- Neověřeno: jestli nastavení UVC přežije vypnutí a zapnutí bez skriptu, chování při nahrávání
  a jestli stačí čekání kratší než 15 s.
