# ViceCityHelmets

**Helmets that stay on, and a GoPro for them, for GTA VI on PC.** By DatSavageCactus.

This is version 1.0.0, for offline story mode.

## What it does

- **38 of the game's own helmets,** 19 for Jason and 19 for Lucia: Sport, Off-Road, Open Face, Half, Skate and Bicycle.
- **They're in the wardrobe:** Accessories > Helmets, sorted by type, with a picture for every color.
- **They stay on,** on foot and on any bike. Take the helmet off and put it back on from the item wheel, under Headgear.
- **A GoPro on your helmet.** Pick Top, Left side or Right side in Accessories > Helmets > GoPros.

Everything is free.

Want to pick your helmets up in a store instead? Add [ViceCityShop](https://github.com/DatSavageCactus/ViceCityShop). The wardrobe then starts with one helmet and fills up with what you take at the shop.

## Requirements

- GTA VI 1.0.2.1. Other versions aren't supported.
- **VISE 1.0.1:** [download](https://github.com/letilav0/VISE/releases/download/v1.0.1/VISE-Runner-Bundle-1.0.1-windows-x64.zip). The mod needs `vise-luau.asi` and `vise-textures.asi` in `plugins`, and VISE's `scripts\lib` files. Copy them in by hand: VISE's own installer moves `ViceHook.dll` out of `mods`.
- **ViceHook:** [download 0.34.0](https://github.com/0x000NULL/vicehook/releases/download/v0.34.0/ViceHook-0.34.0-windows-x64.zip). `ViceHook.dll` goes in `mods`.
- Optional: [BikeLifeVice](https://github.com/DatSavageCactus/BikeLifeVice) 1.4.1. Its F1 menu gets a GoPro page where you can move the camera.

It has only been played on Linux with VODKA 0.9.2.

## Install

1. Close the game and back up your saves.
2. Download the zip from [Releases](https://github.com/DatSavageCactus/ViceCityHelmets/releases) and extract it into the folder that holds `vodka.exe`, so its `scripts` and `mods` folders merge with yours.
3. Start the game. `vise.log` should say `ViceCityHelmets: 1.0.0 ready`.

## Removing it

Take the helmet off first. Then delete `scripts\ViceCityHelmets.luau`, `scripts\GoPro.luau`, `scripts\lib\gopro_wear.luau`, `scripts\lib\gopro_car.luau`, `mods\ViceCityHelmets.asi` and `mods\textures\vicecityhelmets_*.dgtex`.

## Good to know

- The GoPro uses the game's own small action camera as its model.
- The mod never changes the game's Auto Equip Helmet setting.
- The wardrobe pictures are drawn for this mod from the shape of each helmet. Their colors go by the color's name, so a pattern can look a little different on the helmet.

## If something is wrong

- **No Helmets page:** check that `mods\ViceCityHelmets.asi` and `mods\ViceHook.dll` are there, and look in `mods\ViceCityHelmets.log`.
- **Same picture on every helmet:** `vise-textures.asi` is missing from `plugins`.
- **Only one helmet in the wardrobe:** that is ViceCityShop. Get the rest at Two Wheel Fury, or delete `scripts\TwoWheelFuryShop.luau` to see them all.

## Credits and license

MIT License, see [LICENSE](LICENSE). Helmet names and hashes come from [Kerosene](https://github.com/ACDevkit/Kerosene) (MIT). It runs on [VISE](https://github.com/letilav0/VISE) and [ViceHook](https://github.com/0x000NULL/vicehook). Thank you.

This is a fan project. It isn't made or endorsed by Rockstar Games, Take-Two or GoPro.
