# Open Forest v0.1.0

Enable free exploration of the **Warrior Cats: Clans of the Forest** territories.

Open Forest is a UE4SS Lua mod for **Warrior Cats: Clans of the Forest** that lets you disable invisible walls and blocking volumes across loaded gameplay areas. Choose your mode directly from **Settings → Gameplay → Open Forest**. Your selection is remembered between sessions.

## Modes

- **Off** restores the default barriers in the game.
- **On** disables blocking volumes and invisible wall components.
- **Debug** applies the same barrier removal and displays labels for nearby barriers within **6 metres** of your cat, measured to the nearest point on their bounds. It also identifies meshes and components named `InvisibleWall`, including those whose collision was already disabled.

\*\*This version is beta and meant for experimentation. REMEMBER removing boundaries can expose unfinished terrain, places your character could get stuck, missing ground and deep water where your cat may fall. Always return to normal, accessible ground before switching Off.\*\*

## Requirements

- Warrior Cats: Clans of the Forest, Windows Steam version.
- A working UE4SS installation.
- **Optional for Debug labels** — Clan Mod Studio, which supplies `WCModsDraw` and `WCModsView`.

**Off and On work without Clan Mod Studio.** Debug labels require its drawing libraries, installed separately.

## Installation

1. Close the game.
2. Extract the release ZIP.
3. Copy the entire **OpenForest** folder into your active UE4SS **Mods** directory. A typical Steam installation uses:

   ```text
   Warrior Cats Clans of the Forest/
   └── Wrc/Binaries/Win64/ue4ss/Mods/
       └── OpenForest/
           ├── enabled.txt
           ├── README.md
           └── Scripts/
               ├── main.lua
               └── GameplayMenu.lua
   ```

4. Launch the game and open **Settings → Gameplay → Open Forest**.
5. Use Left or Right to choose **Off**, **On** or **Debug**, then leave the Gameplay page to apply your selection.

The first launch defaults to **Off**. Barrier removal happens in batches, and newly loaded areas are checked periodically.

<img width="1280" height="800" alt="image" src="https://github.com/user-attachments/assets/998a551a-9f60-43cd-8a1a-f4d1e57a7cca" />


## Compatibility and limitations

Open Forest is intended for standalone gameplay. Ordinary terrain, rocks and other collision can still block movement. Areas beyond the intended boundaries may have incomplete scenery or no walkable floor. In version Open Forest v0.1.0 there are no safegaurds from entering the water. This is a goal for a future version.

Development testing used the Windows game through CrossOver on an Apple Silicon Mac. Behaviour may vary with game and UE4SS updates. Please leave comments so the mod can be improved! If you get stuck, try to mark the section on the map so barriers can be reimplemented there. 

## Uninstallation

Select **Off**, leave the Gameplay settings page, and close the game. Remove the **OpenForest** folder from your UE4SS **Mods** directory.

<img width="1280" height="800" alt="image" src="https://github.com/user-attachments/assets/de4de658-aa0a-4c0e-8d95-b27084b4a3be" />
Accidental sneak peak at my next mod that adds Night/Day cycles. Just testing it now.

## Credits

AI disclosure: This mod was designed with help from ChatGPT. I'm a Warriors fan, this is my first attempt at a mod and I just wanted to experiment and make this game better. Please help me improve this by trying it out and letting me know how it goes. Debug labels use **WCModsDraw** and **WCModsView** from **Clan Mod Studio**, by **HexOffender and contributors**. These optional libraries are installed separately. [Clan Mod Studio on GitHub](https://github.com/HexOffender/warrior-cats-mods).
