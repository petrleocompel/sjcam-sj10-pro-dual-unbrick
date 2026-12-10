# Skripty na SD kartu

English: [README.md](README.md)

RTOS kamery při každém startu spustí soubor `autoexec.ash` z kořene microSD karty. To je jediný
přístup k běžící kameře, který tento projekt potřeboval: žádná sériová konzole, žádné otevírání
krytu. Příkazy a jejich úskalí jsou popsané v
[docs/sd-card-scripting.cs.md](../docs/sd-card-scripting.cs.md).

| Složka | Co dělá | Co mění v kameře | Stav |
|---|---|---|---|
| [`webcam/`](webcam/) | Udělá z kamery USB webkameru (UVC, H.264) | Jen RAM; nastavení „USB režim“ přepne na UVC příkaz firmwaru | Ověřeno na jednom kusu, počítač s macOS |
| [`ip-camera/`](ip-camera/) | Připojí se k tvé WiFi síti jako klient; obraz poskytuje RTSP server z firmwaru. Nedovolí kameře se vypnout a po pádu WiFi čip znovu spustí | Jen RAM (dvě slova časovače automatického vypnutí); název a heslo WiFi zůstávají na kartě | Ověřeno na jednom kusu po dobu 3,5 hodiny; WiFi čip občas padá, zveřejněná obnova byla zkoušená jen se simulovanými pády |
| [`backup/`](backup/) | Zkopíruje na kartu všechny oddíly flash funkční kamery, které jsou vidět z Linuxu | Nic (čte flash, zapisuje na kartu) | Kopírovací skript je ověřený; časování startu bylo přepracováno a znovu se nespouštělo |
| [`device-info/`](device-info/) | Uloží na kartu device tree a pár údajů o systému | Nic | Stejně jako výše |

## Jak kterýkoli z nich použít

1. Zkopíruj soubory z jedné složky (kromě README) do kořene microSD karty naformátované na FAT.
2. Vlož kartu, připoj kameru k napájení z USB nebo k počítači a zapni ji.
3. Návrat zpět: smaž `autoexec.ash` z karty ve čtečce karet.

Všechny adresy a čísla zpráv v těchto skriptech platí pro firmware **V0.2.5 (2023.04.21)** modelu
Dual Screen. Na jakémkoli jiném firmwaru zapisují řádky `writel` do paměti, která s tím nesouvisí.
Nejdřív si v menu kamery ověř verzi.

## Pravidla

- `sleep` počítá **milisekundy**.
- Nikdy nepoužívej příkazy `t drv nand ...`, ani ve skriptu, ani na konzoli. Pracují s flash.
- Neukládej velké bloky paměti (`savebin`, `saveimage`) hned na začátku skriptu. Skripty, které to
  dělaly, funkční kameru zasekly a musely se z karty smazat.
- Nic v této složce nezapisuje do flash. U kamery, na které ti záleží, to tak nech.
