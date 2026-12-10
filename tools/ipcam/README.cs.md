# Pomůcky pro IP kameru

English: [README.md](README.md)

Nástroje pro práci s kamerou, na které běží [`sdcard/ip-camera/`](../../sdcard/ip-camera/) a která
je ve tvé síti. Komunikují s linuxovou částí kamery přes telnet (root, bez hesla) a s jejím webovým
serverem, takže fungují, jen dokud tyhle služby běží: s `DIAG=yes` v `ipcam.conf`, nebo bez
`TELNET=no` (a pro `wait_recovery.sh` s `WEB=yes`).

Souvislosti: [docs/ip-camera.cs.md](../../docs/ip-camera.cs.md).

Co je potřeba: Python 3, bash, `curl`, `ping`. Vzniklo na macOS.

| Soubor | Použití | Co dělá | Co změní v kameře |
|---|---|---|---|
| `cam_telnet.py` | `cam_telnet.py IP 'command' ...` | Spustí v kameře příkazy shellu a vypíše jejich výstup. Na každý příkaz čeká asi 3 s; delší úlohy spusť v kameře na pozadí a výsledek si přečti později | Cokoli, co udělá tvůj příkaz |
| `find_rtsp.py` | `find_rtsp.py 192.168.1 [--exclude ip,ip]` | Vypíše zařízení v síti /24, která mají otevřený port RTSP. Slouží k nalezení adresy kamery | Nic |
| `live_mon.sh` | `live_mon.sh OUTDIR IP [MAXUPTIME]` | Každých 20 s zapíše dobu běhu, režim úspory energie, rychlost spojení a sílu signálu a hlásí výpadky | Nic |
| `wait_recovery.sh` | `wait_recovery.sh OUTDIR IP [MINUTES]` | Čeká, až `ipcam.log` v kameře ukáže novou obnovu WiFi, a uschová kopii záznamu | Nic |
| `simtest.py` | `simtest.py IP` | Namluví hlídači ve skriptu, že WiFi čip spadl, a pomocí pingu změří výpadek | Kamera asi na půl minuty zmizí ze sítě |
| `push_script.sh` | `push_script.sh CAMERA_IP MY_IP FILE [restart]` | Vymění `ipcam.sh` na kartě běžící kamery: jednou nabídne soubor přes HTTP, nechá kameru, aby si ho stáhla, porovná MD5 a zkopíruje ho na kartu. S `restart` se vymění i běžící skript | Přepíše `ipcam.sh` na kartě |

Příklady:

```sh
python3 find_rtsp.py 192.168.1
python3 cam_telnet.py 192.168.1.50 'cat /proc/uptime' 'wl PM; wl rate; wl rssi'
curl http://192.168.1.50/DCIM/ipcam.log | grep '^=='
./live_mon.sh /tmp/cam 192.168.1.50 7200
python3 simtest.py 192.168.1.50
./push_script.sh 192.168.1.50 192.168.1.10 ../../sdcard/ip-camera/ipcam.sh restart
```

## Stav

`cam_telnet.py`, `find_rtsp.py` a `push_script.sh` běžely v téhle podobě. `live_mon.sh`,
`wait_recovery.sh` a `simtest.py` se používaly s českými hlášeními; tady jsou hlášení přeložená
a `wait_recovery.sh` hledá anglické řádky záznamu ze zveřejněného `ipcam.sh`. U přeložených souborů
se kontrolovala jen syntaxe.

## Poznámky

- `autoexec.ash` se po síti vyměnit nedá: kamera ho odmítne přepsat, dokud běží. Na to dej kartu
  do čtečky.
- Ke kameře, která má `TELNET=no` a nemá `DIAG=yes`, se žádný z těchhle nástrojů nedostane. Pro
  běžný provoz je to zamýšlený stav.
- Nemiř `find_rtsp.py` na sítě, které nejsou tvoje.
