# DLSS 5 for SWG Restoration (SWG edition)

The SWG edition of the RenoDX DLSS 5 add-on for ReShade, with its own in-game
panel, for the DirectX 12 client of Star Wars Galaxies Restoration. Made by
Prock, a SWG Restoration fan.

This is a fan project. It is not affiliated with or endorsed by SWG
Restoration, Lucasfilm or NVIDIA.

## What it does

- **DLSS 5**: NVIDIA's neural rendering, run on SWG's own DLSS output before
  SWG draws its HUD, so the HUD stays as it is. F6 turns it on and off.
- **The panel**: press Home or Ctrl+Shift+D in game. The front page has five
  looks as tiles, plus Strength, Brightness, Warmth, Speed and Turbo. Fine-tune
  has the tabs DLSS 5, Picture, Light, Water and Speed.
- **Picture**: Sharpen, Clarity, Vibrance, Vignette, Brightness and Warmth.
- **Light**: Bloom, and Bounce light with soft contact shadows.
- **Water**: reflections, ripples that stay put on the lake, murk, tint, and
  a wake when you swim or wade.
- Picture, Light and Water also work without DLSS 5: with DLSS 5 switched
  off, or with SWG's Upscaling set to Off, FSR or XeSS.

What changed in each version: [CHANGELOG-SWG.md](CHANGELOG-SWG.md).

**New here? Read the [player guide](docs/SWG-GUIDE.md)**: installing, setting
up SWG, every setting in the panel, speed tips and troubleshooting.

## Installing

Run `SWG-DLSS5-Setup-<version>.exe` from the releases. The installer:

- finds your SWG folder,
- checks your graphics card and driver,
- downloads ReShade from reshade.me and the NVIDIA model from their public
  sources, and verifies every download by SHA256,
- backs up the files it replaces.

You can uninstall it in Windows Settings. DLSS 5 needs an NVIDIA RTX card.

## Building

- **The add-on**: Visual Studio 2022. First run
  `git submodule update --init --recursive`, then
  `cmake --build --preset vs-x64-release --target dlss5`. The build makes
  `build.vs/Release/renodx-dlss5.addon64`.
- **A release**: run `Release-Bauen.ps1 -Version x.y.z`. It reads
  CHANGELOG-SWG.md, writes `src/addons/dlss5/patch_notes.h` and builds the
  add-on and the installer.
  - It looks for the installer's working folder in
    `$env:SWG_DLSS5_TOOLS\build`, and by default in
    `%USERPROFILE%\dlss5-tools\build`.
  - That folder holds the files in `installer/`, `art/`, a `payload/` folder
    and Inno Setup 6.7.
  - The installer graphics and tile pictures are made from SWG screenshots
    and are not in this repository. `installer/make-art.ps1` makes them from
    a screenshot of your own.
- The scripts and their comments are in German.

## Where the SWG edition lives

- `src/addons/dlss5/simple_panel.hpp`: the panel.
- `src/addons/dlss5/finish_stage.hpp` and `shaders/finish_*`: Picture, Light
  and Water.
- `src/addons/dlss5/dlssnr.hpp`: the add-on, with SWG's hooks. That includes
  the path without DLSS 5, before the HUD.
- `installer/`: the installer's sources.
- `CHANGELOG-SWG.md`: the patch notes.

## Credits and licence

MIT, see [LICENSE](LICENSE). Built on:

- [RenoDX](https://github.com/clshortfuse/renodx) by Carlos Lopez Jr.
  (clshortfuse). Its readme is [README-RenoDX.md](README-RenoDX.md).
- The RenoDX DLSS 5 add-on,
  [RenoDX-DLSS5-Generic](https://github.com/Yukikaze20170315/RenoDX-DLSS5-Generic)
  by Yukikaze20170315 (v8.5.0-rc10).
- [FoveatedDLSS5](https://github.com/maximedgoulet/FoveatedDLSS5) by
  maximedgoulet, the repository this tree was cloned from.
- [ReShade](https://reshade.me) by crosire.

This repository does not contain NVIDIA's DLSS runtimes, the DLSS 5 model or
ReShade itself. The installer downloads them from their own sources, and they
keep their own licences.
