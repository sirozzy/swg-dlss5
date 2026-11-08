# DLSS 5 for SWG Restoration: player guide

Everything you need to install, set up and use the SWG edition of the DLSS 5
add-on. It is a fan project, unofficial and not affiliated with SWG
Restoration, Lucasfilm or NVIDIA.

- [Requirements](#requirements)
- [Installing](#installing)
- [Turning DLSS 5 on in SWG](#turning-dlss-5-on-in-swg)
- [Keys](#keys)
- [The panel](#the-panel)
- [Without DLSS 5](#without-dlss-5)
- [Speed](#speed)
- [Updating](#updating)
- [Troubleshooting](#troubleshooting)
- [Uninstalling](#uninstalling)
- [What goes where](#what-goes-where)

## Requirements

- **An NVIDIA RTX graphics card.** RTX 40 or 50 is recommended. RTX 20 and 30
  work with a model variant made for them, but DLSS 5 costs much more
  performance there. AMD and Intel cards cannot run DLSS 5.
- **An up-to-date NVIDIA driver**, 616.56 or newer.
- **SWG Restoration with the DirectX 12 client**, with the launcher fully
  updated.
- **An internet connection** while installing.
- **SWG must be closed** while installing.

## Installing

1. Download `SWG-DLSS5-Setup-<version>.exe` from the releases.
2. Close SWG and run the installer. It needs no administrator rights.
3. The installer:
   - finds your SWG Restoration folder,
   - checks your graphics card and driver,
   - downloads ReShade 6.8.0 from reshade.me and NVIDIA's DLSS 5 model for
     your card from a public source (about 200 to 250 MB),
   - checks every download against a SHA256 checksum,
   - backs up any file it replaces.
4. Everything goes into `SWG Restoration\x64\dx12`, the DX12 client's folder.
   Nothing else on your PC is changed.

## Turning DLSS 5 on in SWG

1. Start SWG Restoration through the launcher as usual. It must be the DX12
   client.
2. In SWG's graphics options, set:
   - **Upscaler** to **DLSS**. DLSS 5 cannot run unless SWG's DLSS is on.
   - **Quality** to **DLAA** for the best image, or **Quality** if you need
     more FPS.
3. Press **Home** in game to open the panel and pick a look.

## Keys

| Key | What it does |
| --- | --- |
| Home or Ctrl+Shift+D | Opens and closes the panel |
| F6 | Turns DLSS 5 on and off anywhere in the game |

While the panel is open, the game ignores your keyboard and mouse.

If you would rather have ReShade's own menu on Home, switch on Advanced >
System > "Home opens ReShade's menu". The panel then stays on Ctrl+Shift+D.

## The panel

Everything you change is saved automatically.

### Front page

- **DLSS 5**: the switch at the top, the same as F6.
- **Info widget**: a small box in a corner with your look, the FPS and what
  DLSS 5 costs, shown while the panel is closed. Its corner is set in
  Advanced > System.
- **Hold to compare**: hold it to see the picture without DLSS 5.
- **Looks**: five tiles.
  - **Default** is DLSS 5 alone, with no extras.
  - **Kashyyyk**, **Tatooine Day**, **Tatooine Night** and **Interior** were
    tuned in the places they are named for.
  - **More** shows your own looks, **Save current look**, and **Copy look**
    and **Paste look** to share a look as one line of text, for instance in
    Discord. Copy look writes every setting into the clipboard; Paste look
    takes such a line from the clipboard, even from inside a longer post,
    applies all of it and saves it as your own look.

  A built-in look sets all of its settings but keeps your Speed and Turbo.
- **Strength, Brightness, Warmth, Speed, Turbo**: the settings you will
  change most. They are explained below.
- **Cost**: what DLSS 5 takes out of each frame, in milliseconds and as a
  share of the frame time.

Which five looks show as tiles, and a picture for each, is set in Advanced >
Front page. **Use view** takes a tile's picture from your current view.

### Fine-tune

Fine-tune holds every setting, in five tabs. The name at the top is the look
these settings belong to. Once you change something it becomes "your own mix"
until you **Save** it as a look of your own. **Delete** removes one of your
own looks; click twice to confirm.

**DLSS 5**: what the model does.

| Setting | What it does |
| --- | --- |
| Style | Default (the model's own look), Natural (soft, true to life) or Cinematic (film-like contrast) |
| Strength | How strongly DLSS 5 changes the picture. 100 % is the default. |
| Detail | How strongly DLSS 5 redraws surfaces and fine structure. |
| Light | Light and contrast: how strongly DLSS 5 reshapes brightness, area by area. |
| Colour | How much DLSS 5 changes the colours. 0 % keeps SWG's own colours. Unlike Strength, light and detail stay. |
| Faces | Lets the model find people, so Skin applies to their skin. It also shifts brightness by about 2 %. |
| Skin | How much the model reworks skin (needs Faces). 0 % is the least, 100 % is stock. |
| Protect sky | On by default: the sky and space keep SWG's own look. On a starfield or a smooth sky DLSS 5 can invent blotchy patterns; ships, stations, creatures and the land keep DLSS 5. |

**Picture**: the finishing touches.

| Setting | What it does |
| --- | --- |
| Brightness | The whole picture brighter or darker. 100 % leaves it as it is. |
| Warmth | Colder toward moonlight blue, warmer toward lamplight and sun. 0 % leaves it as it is. |
| Vibrance | Stronger colours, the muted ones first. 100 % leaves them as they are. |
| Sharpen | Crisper edges and fine detail, without halos. 0 % is off. |
| Clarity | Brings out the structure of rock, ground and cloth with local contrast. 0 % is off. |
| Vignette | Darkens the corners a little, as a camera lens does. 0 % is off. |

**Light**

| Setting | What it does |
| --- | --- |
| Bloom | A soft glow around lamps, fire and the bright sky. 0 % is off. |
| Bounce light | Experimental. Lit surfaces throw coloured light onto their surroundings, with soft contact shadows. |
| Bounce | How much light lit surfaces throw onto what is around them. |
| Contact shadow | Soft shadow where surfaces meet and in creases. 0 % is off. |
| Reach | How far the light travels. Further is softer but can show halos. |
| Bounce colour | How strongly the bounced light takes the colour of the surface it comes from. |

**Water**: for lakes, rivers and the sea.

| Setting | What it does |
| --- | --- |
| Reflections | The water mirrors banks, trees and sky. Above 100 % they also show when you look down more steeply. 0 % is off. |
| Reflection blur | Softens the reflections as a real water surface does. 0 % is a mirror. |
| Water ripples | Moving waves: the reflections ripple and the bottom wavers. They stay put on the lake as you turn and move. 0 % is still water. |
| Water murk | How quickly the water hides the bottom: 50 % is a lake, 100 % hides it within a metre. 0 % is SWG's clear water. |
| Water tint | Deep water turns blue-green and hides the bottom, while the shallows stay clear. 0 % is SWG's own water. |
| Water wake | A switch: rings and a wake behind whatever moves through the water, including you. |

**Speed**: Speed, Passes, Turbo and Runs on. See [Speed](#speed).

### Advanced

- **Front page**: which five looks show as tiles, and their pictures.
- **Model**: Stability keeps fine detail from boiling; Auto is recommended.
  HUD fix is the model's UI correction: leave it off unless the HUD looks
  wrong with DLSS 5.
- **Performance**: DLSS 5's working resolution and the cost meter.
- **View**:
  - **Camera FOV** is SWG's vertical field of view, which the game does not
    hand over. Change it only if surfaces look lit from the wrong side. The
    water ripples measure the real one themselves while you turn.
  - **Show** lets you see the bounce light, the contact shadow or the
    game's depth on their own, for tuning.
- **Colour & Tone**: expert controls that reshape what DLSS 5 returned.
- **PC & Game**: your graphics card, driver and versions. **Copy to
  clipboard** copies them for a support post.
- **System**: the Info widget's corner, the Home key, the F6 key, and Reset
  all settings.
- **Patch notes**: what changed in every version.
- **Credits**.

The three coloured dots at the bottom of the panel switch its skin: SWG
Gold, Hologram or Modern clean.

## Without DLSS 5

Picture, Light and Water also work without DLSS 5:

- with DLSS 5 switched off (F6 or the switch on the front page), or
- with SWG's Upscaler set to Off, FSR or XeSS.

They go on before SWG draws its HUD, so the HUD stays as it is. In Fine-tune,
Strength, Speed and the DLSS 5 tab are greyed out then, because they only
work with DLSS 5.

## Speed

DLSS 5 costs GPU time: about 2 to 4 ms a frame on an RTX 4090 with one
pass. The built-in looks run it twice, which doubles that. The front page
shows what it costs on your PC.

What helps most, in order:

1. **Passes 1 instead of 2** (Fine-tune > Speed). This is about twice as
   fast. Every extra pass costs a full pass.
2. **Speed**: Sharpest (full resolution), Quality (67 %), Balanced (58 %),
   or Fastest (50 %). Below Quality, DLSS 5 gets only a little faster,
   because every pass has a fixed cost.
3. **Turbo** (experimental): DLSS 5 runs on every second frame and carries
   its result over to the frames between. That gives about 1.5 to 2 times
   the FPS, but a faint ghost can show around moving characters. Turbo
   needs Runs on Upscaled or Present, and Stability on Auto or Always.

**Runs on** (Fine-tune > Speed) decides where DLSS 5 runs:

| Choice | Where DLSS 5 runs |
| --- | --- |
| Upscaled (recommended) | On SWG's DLSS output, before the HUD. Picture, Light and Water need this one. |
| Render | On the image before SWG's DLSS upscales it. SWG runs DLSS twice a frame, so this can cost twice as much. |
| Present | On the finished frame, HUD included. |

## Updating

Run the new installer over the old one. Your settings and your own looks
stay. ReShade and the NVIDIA model are only downloaded again when they are
missing or a new version needs different ones, so an update takes seconds.
In game, the panel shows what's new once after an update.

A SWG update can replace the DX12 folder. If DLSS 5 is gone after a SWG
update, run the installer again.

## Troubleshooting

**DLSS 5 does nothing.**
Check that SWG's Upscaler is set to DLSS, and that DLSS 5 is on (F6 or the
switch on the front page). The front page's cost figure shows whether it
runs.

**I see no water effects, or Picture and Light change nothing.**
- Default has no extras: pick another look, or turn the settings up in
  Fine-tune.
- With DLSS 5 on, Runs on must be Upscaled.
- Picture, Light and Water only work in SDR. If SWG runs in HDR, they stay
  off.
- The water settings act on real water only: lakes, rivers and the sea.

**It is too slow.**
See [Speed](#speed). Passes 1 helps the most.

**The HUD looks wrong.**
Set Runs on to Upscaled, which leaves the HUD alone. If it still looks wrong,
try HUD fix in Advanced > Model.

**Asking for help.**
Use Advanced > PC & Game > Copy to clipboard and paste it into your post.
The installer writes its log to `%LOCALAPPDATA%\SWG-DLSS5\install.log`, and
ReShade's log is `SWG Restoration\x64\dx12\ReShade.log`.

## Uninstalling

Open Windows Settings > Apps > "DLSS 5 for SWG Restoration" > Uninstall. This
removes exactly the files the installer put in and restores anything it
backed up. The looks you saved yourself (`SWG-DLSS5-Presets.ini`) are kept.

## What goes where

Everything is in `SWG Restoration\x64\dx12`:

| File | What it is |
| --- | --- |
| `dxgi.dll` | ReShade 6.8.0 |
| `renodx-dlss5.addon64` | The DLSS 5 add-on, SWG edition |
| `nvngx_dlssnr.dll` | NVIDIA's DLSS 5 model |
| `ReShade.ini` | Your settings |
| `SWG-DLSS5-Presets.ini` | Your own looks |
| `SWG-DLSS5-Thumbs\` | The tile pictures |
| `SWG-DLSS5-LICENSE.txt` | The add-on's licence and credits |

## Please note

- This is unofficial, a hobby project. NVIDIA has not released DLSS 5 for
  this kind of use. The model is an unreleased build, downloaded from a
  public source and not shipped with the installer. Use it at your own risk.
- SWG Restoration is an online server. ReShade only changes what you see,
  but the server's rules still apply.
