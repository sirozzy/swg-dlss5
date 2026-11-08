# DLSS 5 for SWG Restoration - patch notes

Newest first. This file is the one source of the patch notes: Release-Bauen.ps1
builds the panel's "What's new" (src/addons/dlss5/patch_notes.h), the installer's
version and the Discord post from it. Each release is a `## <version> - <date>`
heading followed by one `- ` line per change. Write them for players, in English.

## 1.4.2 - 2026-11-08
- New: Protect sky (Fine-tune > DLSS 5, on by default): the sky and space keep the look SWG gives them. On a starfield or a smooth sky DLSS 5 could invent a maze of blotches - in space over Dantooine it was plain to see even at one pass. Ships, stations, creatures and the land keep DLSS 5.

## 1.4.1 - 2026-11-07
- New: Copy look and Paste look (Looks > More): share your look as one line of text, for instance in Discord. Copy look puts every setting into the clipboard - Speed, Passes and Turbo too, so whoever pastes it gets exactly your picture. Paste look takes such a line from the clipboard, even from the middle of a longer post, applies all of it and saves it as your own look.
- Changed: Water wake (Fine-tune > Water) is now a switch. On is the 300 % the built-in looks use.
- Fixed: Water reflections no longer runs under its slider - it is now called Reflections.
- Changed: updating is much quicker - the installer keeps the ReShade and NVIDIA model files you already have instead of downloading them again.
- Fixed: once you had chosen "Replace existing ReShade settings" in the installer, it came back ticked on every update and reset your settings again. A reset now also keeps a dated copy of your old settings.

## 1.4.0 - 2026-11-02
- New: NVIDIA's newer DLSS 5 model 310.9.16 for RTX 40/50, which is much faster: up to 30% more fps. Same spot, same settings: an RTX 4090 went from 92 to 120 fps, as DLSS 5 now costs 4.8 instead of 6.9 ms a frame.
- New: RTX 20/30 cards get a variant of the model made for them: up to 125% more fps. On an RTX 3080 DLSS 5 now costs 9.4 instead of 29.8 ms a frame - from 28 to 63 fps.

## 1.3.2 - 2026-10-31
- Fixed: on water far off, the ripples rode along with you as you moved toward it, until you came close. They now hold still on the lake from afar too.
- Fixed: with DLSS 5 switched off and SWG's Upscaling on DLSS, Picture, Light and Water were applied twice a frame, and the ripples turned along with the camera.

## 1.3.1 - 2026-10-31
- Fixed: on some PCs Picture, Light and Water did nothing without DLSS 5, as SWG draws its picture a little differently there. They now work on those PCs too.

## 1.3.0 - 2026-10-31
- New: Picture, Light and Water now work without DLSS 5 too - with DLSS 5 switched off, or with SWG's Upscaling set to Off, FSR or XeSS. They go on before SWG draws its HUD, so the HUD stays as it is.
- Changed: without DLSS 5, Fine-tune > Picture, Light and Water stay adjustable; Strength, Speed and the DLSS 5 tab are greyed out, as they only work with DLSS 5.

## 1.2.1 - 2026-10-30
- New: Water murk (Fine-tune > Water): the water swallows the bottom as a real lake does - turquoise in the shallows, deep blue-teal a few metres out - instead of SWG's glass-clear lakes. The built-in looks use it.
- Changed: Water reflections above 100 % also show when you look down more steeply, and brighter; looking down, the water mirrors the sky and hills too.
- Fixed: the water flickered when you turned the camera quickly.
- Fixed: stripes in the reflections along the far shore, and ghost copies of your character on the water.
- Fixed: seagrass and reeds near the surface no longer let the bottom shine through.
- Fixed: with reeds or grass right in front of the camera, the ripples on the water swirled like a whirlpool.

## 1.2.0 - 2026-10-30
- New panel: the front page shows five looks as tiles plus More for your own, with Strength, Brightness, Warmth, Speed and Turbo below. Fine-tune holds every other setting in five tabs: DLSS 5, Picture, Light, Water and Speed.
- New: four built-in looks - Kashyyyk, Tatooine Day, Tatooine Night and Interior - tuned in the places they are named for. They keep your Speed and Turbo. Which five tiles show, and a picture for each from your own view: Advanced > Front page.
- New: finishing touches (Fine-tune > Picture): Sharpen, Clarity, Vibrance, Vignette, Brightness and Warmth.
- New: water (Fine-tune > Water): reflections of banks, trees and sky, ripples out to the horizon that stay put as you turn, a blue-green tint for deep water, and a wake behind you when you swim or wade.
- New: Bloom and Bounce light (Fine-tune > Light): a glow around lamps and the sky, and light bouncing off lit surfaces with soft contact shadows.
- New: Info widget (beside DLSS 5): your look, the FPS and what DLSS 5 costs in a corner while the panel is closed.
- Changed: the old presets are gone (Prock's Favourite, Prock's Cinematic, Natural, Performance); your own presets now save every setting. Picture, water and light need DLSS 5 on Upscaled, the default.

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
