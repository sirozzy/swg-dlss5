# DLSS 5 for SWG Restoration - patch notes

Newest first. This file is the one source of the patch notes: Release-Bauen.ps1
builds the panel's "What's new" (src/addons/dlss5/patch_notes.h), the installer's
version and the Discord post from it. Each release is a `## <version> - <date>`
heading followed by one `- ` line per change. Write them for players, in English.

## 1.1.2 - 2026-10-29
- New: Turbo (experimental, off by default, below Speed). DLSS 5 runs on every second frame and carries its result over to the frames between: about 1.5 to 2 times the FPS (RTX 4090 with Prock's Favourite: 98 instead of 63 FPS). Works on Upscaled and Present, not on Render. A faint ghost can show around moving characters.
- Changed: DLSS 5 now runs on Upscaled by default, before SWG draws its HUD, so the HUD is left as it is. New installs and the built-in presets use it. Your own settings stay as they are: pick a built-in preset again, or Advanced > Runs on > Upscaled, to switch.
- New: Colour slider below Light. 0 % keeps SWG's own colours, 100 % is DLSS 5's (the default). Turn it down if DLSS 5 looks washed out to you: unlike Strength, light and detail stay.
- New: patch notes. After an update the panel shows what's new once; every release is listed under Advanced > Patch notes.
- New: the version number is shown in the panel header, in the installer and in Windows' list of apps.
- New: "Make it faster". When DLSS 5 takes a big share of the frame time, the panel offers the step that helps most: 1 pass instead of 2 (about twice as fast), then Speed Quality, then Turbo.
- Changed: clearer speed tips. Below Quality (67 %) DLSS 5 gets only a little faster, because every pass has a fixed cost - fewer passes help far more.
- Changed: Advanced > Runs on warns when "Render" is picked: SWG runs DLSS twice per frame there, so it can cost twice as much as "Upscaled" or "Present".

## 1.1.0 - 2026-10-25
- New: the DLSS 5 panel in game. Press Home or Ctrl+Shift+D.
- Looks (Default, Natural, Cinematic), Strength, Detail and Light sliders, and four speeds.
- Presets, including Prock's Favourite, and your own saved looks.
- Hold to compare: see the picture without DLSS 5 while you hold the button.
- Three panel skins: SWG Gold, Hologram and Modern clean.
- Advanced view with the expert settings, your PC's details and the credits.
- The installer now brings the SWG edition of the add-on and only downloads ReShade and the NVIDIA model.

## 1.0.0 - 2026-10-25
- First release: one installer sets up ReShade, the RenoDX DLSS 5 add-on and the NVIDIA model for the DX12 client.
- Finds your SWG folder, checks your graphics card and driver, verifies every download and backs up existing files.
- F6 turns DLSS 5 on and off. Uninstall cleanly in Windows Settings.
