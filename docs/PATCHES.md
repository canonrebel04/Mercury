<img src="https://github.com/Alex313031/Mercury/blob/main/logos/Mercury_256.png" width="144">

## List of patches included in Mercury <img src="https://raw.githubusercontent.com/Alex313031/Mercury/main/logos/patches.png" width="32">

 - Compiler modifications include [AVX](https://en.wikipedia.org/wiki/Advanced_Vector_Extensions), [AES](https://en.wikipedia.org/wiki/AES_instruction_set), [LTO](https://en.wikipedia.org/wiki/Interprocedural_optimization#WPO_and_LTO) and [PGO](https://en.wikipedia.org/wiki/Profile-guided_optimization).
 - Disable all telemetry and reporting.
 - Remove all debugging constructs and enable hardening by default.
 - Enable backspace to go back, and GPU acceleration by default.
 - Enable [Global Privacy Control](https://globalprivacycontrol.org/#about). Do Not Track stays off (the Firefox default; sites ignore it and it adds a fingerprinting bit).
 - Isolate extension content-script resources (`privacy.antitracking.isolateContentScriptResources`).
 - Disable Pocket, highlights, and suggested content on the new tab page.
 - Restore top bar to ~ESR78 state with home button and developer button.
 - Allow installing unsigned extensions.
 - Branding changes
 - Enable [JPEG XL](https://jpegxl.info/) by default
 - Implemented performance tweaks from [BetterFox](https://github.com/yokoffing/Betterfox).

&ndash; Some help in creating these patches came from [LibreWolf](https://librewolf.net/), [Waterfox](https://www.waterfox.net/), [FireDragon](https://github.com/dr460nf1r3/firedragon-browser), [PlasmaFox](https://github.com/torvic9/plasmafox), [Ghostery](https://github.com/ghostery/user-agent-desktop), and [GNU IceCat](https://www.gnu.org/software/gnuzilla/).

&ndash; Any other code/patches are written from scratch by [me](https://thorium.rocks/about).

## Patch URLs for me to use when rebasing.

https://gitlab.com/librewolf-community/browser/source/-/blob/main/patches/ui-patches/firefox-view.patch

https://gitlab.com/librewolf-community/browser/source/-/blob/main/patches/allow-JXL-in-non-nightly-browser.patch

https://gitlab.com/librewolf-community/browser/source/-/blob/main/patches/windows-theming-bug.patch

https://gitlab.com/librewolf-community/browser/source/-/tree/main/patches

https://github.com/ghostery/user-agent-desktop/blob/main/patches/0018-Ghostery-Theme.patch
