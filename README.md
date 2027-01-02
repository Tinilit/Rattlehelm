# Rattlehelm

Rattlehelm is a Godot 4.7.2 project. Choose **Solo** or **Co-op** in the browser to start in the **Adventurers’ Guild**. Each run opens in one of ten halls. The whole party sees the same hall and can return to it. A party wipe starts the next run in a different hall. From source, open `project.godot` in Godot and press **F5**. Every player starts with one dagger in the main hand, an empty off hand and plain clothing with 0% armor. The backpack starts empty each run. Equip a staff in the off hand and right-click to cast lightning, breathe fire or heal your party. Cross the hall to line up with the practice target or approach the Workshop on the left. [Play in the browser](https://tinilit.github.io/Rattlehelm/)

## Guild contracts

Choose adventures at the guild board. Press **F** or **RT** at the starting point or beside the roofed notice board to the right of the shield-marked door. On a touchscreen, tap **Guild contracts**. Pick either of the first two locations and choose **Start quest**. In co-op, one selection sends the whole party. The host browser saves a separate green check for each completed quest, in either order.

1. **Demon village** starts on Lantern Row. Clear the second portal on street 10 to finish the contract. The party runs past the right edge and regroups at the board with its gear. A green check marks the village. Choose **Replay** to fight the demons again.
2. **The restless dead** can be your first quest. Fight through sixteen open-air stretches of the cemetery, from Raven Hill to The Last Hill. Follow the arrows on the cobblestones. The wrought-iron gates in areas 2, 10 and 14 lead to traders. The one in area 6 leads to the priest. Each equipment chest here has a 20% chance of containing a Bone helmet, body armor or legwear. The three remaining destinations are locked.

**Zombies** walk with outstretched arms and jump over gaps to pursue you. At zero HP they fall for five seconds, then get up at full health. Left-click beside a fallen zombie to kneel and drive a wooden stake into its heart. Auto also uses the stake. The kill counts at the moment of impact. If interrupted, try again before the zombie rises. A lethal explosion, a dismembering critical hit or a fall into a chasm kills it outright. Carrying or throwing a fallen zombie pauses its recovery.

**Raven lich** has a 37.5% chance to appear on each cemetery street from area 3 onward. Two vampire knights screen the lich from the party, leaving room for a grenade blast between them and the caster. The lich retreats across gaps, can awaken a dormant rift once and can carve one new rift where the floor is clear. Each ritual adds ten zombies. Interrupt the raised staff to stop the ritual. A fallen lich gets up at full health after five seconds unless staked.

**Hexfire Bolt** tracks a player during the first 0.6 seconds of the cast. It locks for 0.3 seconds, then flies straight. Dodge sideways or take cover behind a barrel. The explosion deals 14 base damage and leaves green fire on solid ground for five seconds. The flames deal 3 base damage every half second. The explosion and fire hurt both sides, even with friendly fire disabled.

**Vampire knights** sprint into melee with 486 base HP, nine times a common zombie’s health. Heavy blows can push them back. Even at 1 HP, they stay on their feet and resist lifting. One in four carries a necrosword that deals 20% more damage. While kneeling they deflect bullets, shotgun pellets and even railgun fire with a large necroshield. Ricochets can hit other enemies, your teammates or you, even with friendly fire off. Players take a quarter of the shot’s base damage before armor and shield protection. Watch for the violet glow. It protects the knights from magic for five seconds, followed by seven seconds of vulnerability.

**Breaking the necroshield.** Blocked shots and frontal melee blows spread cracks across the shield. It shatters after absorbing 500 damage. The breaking blow is still blocked and the last round still ricochets. The knight keeps its sword and magic ward. Even if it revives, its shield stays broken.

**Finishing a knight.** Left-click once beside a fallen knight to kneel and drive the stake through its armor. The kill counts on the fourth hammer blow. You can move again while the knight twists, exhales and fades with the stake still in its chest. If interrupted before the last blow, start again before it rises with full health after five seconds. At zero HP, you can also lift the knight with **Q** and throw it into a chasm.

**Leaving a fight.** The east passage to the next area stays open during combat, including at the first demon portal. Leaving enemies behind awards no victory, boss chest or revival. Side houses still require a clear street. Defeat the final wave in the village or finish the last undead on The Last Hill to complete that contract.

**Ground fighting.** Press **Q** next to a standing or downed regular enemy. Aim with the mouse and press **Q** again or left-click to throw. Brutes and bosses resist lifting. A thrown enemy stays down for three seconds. Hold left click up close to repeat the same stomp or soccer kick. The enemy stays down during the sequence. A new sequence rolls a fresh choice.

**Village platforms.** Watch the shadow under your boots. Use a single jump for a low step. To reach the highest platform straight from the ground, jump again near the top of your first jump.

**Cemetery stonework.** A single hit shatters a cracked headstone and frees the space it occupied. Pick up the gold by walking over it. The taller angel, obelisk, knight and raven monuments withstand explosions and block even a double jump. Walk around their bases.

**Chasms.** In the second contract, connected tiles form broad hollows, hooks and winding faults. Some span the full depth of the road. A running jump clears a two-tile neck. To cross the widest sections, jump again just after the peak. Zombies and Auto look for narrower crossings. Throw a zombie into a chasm to finish it. A guard who falls takes 24 base damage and returns to their own last safe footing.

**Cemetery encounters.** The first area has four zombies and solid ground. The second introduces a green rift with five more zombies. In patrols without a lich, the third area has ordinary chasms and a vampire knight guarding six zombies. The fourth combines seven zombies, a knight and a ten-zombie rift. A second knight joins in the fifth area. From there, each battle area has two knights and a ten-zombie rift.

**Green mist.** When anyone in the party approaches a glowing chasm, zombies climb out in small groups along both banks. They can be attacked once they reach the paving. The glow fades as the last zombie climbs out. The gap remains dangerous.

## Choose a body

Every new game starts with **Smith** for solo players, hosts and guests. Open the inventory with **Tab** (or the backpack on touch screens). Choose **Ember Guard** or **Smith** above the character. The nearby Workshop (**I**) has the same selector beside Close. Each party member can switch independently, even during an action.

Smith starts in a rolled-sleeve linen shirt, a red sash tied at the hip, plain trousers and leather boots. The sash is part of the shirt and grants no armor. The face, hairstyle, facial hair and helmet follow your selections. Smith keeps both hands bare with every outfit. Equipping chest armor replaces the sash and adds shoulder guards that lift slightly as the arms rise and settle back against the chest. Both bodies can mix Hauberk, Scale and Blacksteel pieces. Forge pieces unlock after the first portal.

**Leather, Chainmail and Plate** are exclusive to Ember Guard. Switching to Smith returns their helmets, body armor and legwear to your backpack and removes their protection. You can equip them again after switching back. Compatible pieces, weapons and the current action stay in place.

## Browser co-op

Choose **Co-op** to host a room and use **Copy invite** to send a private link to up to three friends. They open the link and press **Join party**. Anyone with the link can join an available slot. Keep the host tab open and active. **Leave** ends the room for everyone if you are the host.

If a friend sees **Room not found** or the host sees **Reconnecting…**, use **Direct**. The host sends a one-use link and keeps the dialog open. The friend clicks **Join party**, then **Copy reply** and sends the code back. The host pastes it and clicks **Connect** within three minutes. Create a separate link for each friend. Both codes can contain IP addresses, so share them privately with trusted friends only.

- **Recognize your party.** P1 has swept-back hair and a handlebar moustache, P2 tousled auburn hair with a pointed beard and trimmed moustache, P3 long silver hair and a full beard, and P4 a blond crop with a boxed beard and imperial moustache. The Workshop can change these starting looks.
- **Move together.** The camera follows the group. P1 and every manually controlled guest press **F**, use **RT** or tap the prompt at the **same entrance** in any order. Guests on **Auto** walk to P1’s chosen door and confirm on arrival. At a forward passage only living players need to confirm. Fallen players travel with the group and still need help at the next entrance. If P1 falls, Auto guests follow the living player who confirms the passage. Walking away cancels your confirmation. If P1 walks away, Auto guests resume following P1.
- **F** also lets each guard search, open chests, take gear from racks and altars, use wells and visit Havel. Walk over coins and loose rounds to collect them.
- **Share the loot.** Everyone uses the [same backpack](#shared-bag) and gold balance. A new arrival gets a dagger and immediate access to the party’s supplies. Changing rooms or reviving keeps acquired gear. The lightning book teaches the whole party and a well restores full HP and mana to every living player.
- **Check your player number at the top left.** Your HUD shows your HP, mana and loaded magazines alongside the party’s loose ammunition for your guns.
- **Tab** opens the shared bag, **J** opens recipes and **I** opens the nearby Workshop. Use **F** at Havel’s counter. These menus pause play for everyone. The player who visits Havel buys and sells for the party.
- **Friendly fire** starts on at 25% base damage before armor. The host can toggle **Friendly fire** (**FF** on small screens) beside **Copy invite**. With it off, shots and grenades pass through teammates. Blades, explosions and the flamethrower cannot hurt them either. Everyone sees the same setting, including late arrivals. It lasts until the host closes the session.
- **Stay together.** Spells never auto-target allies. Segmented HP and mana bars appear above each guard. Approach a fallen teammate and press **F**, use **RT** or tap **Revive**. You can help during a fight. Your guard performs chest compressions or rescue breaths for three seconds, then your ally gets up with 33 HP and their remaining mana. Taking damage interrupts the rescue. Auto helps when nearby threats are gone. Clearing a room leaves teammates down until someone helps them. If everyone dies, the party starts a fresh run in the guild with the same connection and looks. Solo death starts a fresh run too.

### Guest controls

- **Keyboard and mouse** — Use WASD or arrows to move and point to aim. Left click attacks, right click uses the off hand and middle click thrusts. Use **Space** to jump or get up, **Shift** to dash, **R** to reload and **1–4** to use consumables. **Q** lifts or throws a regular enemy or a barrel. **E** switches between your two weapon sets. Set up each one in **Tab**. In the guild, **V** opens the guest training panel. Loadout and attack choices affect your guard. Target, speed and diagnostics affect everyone.
- **Touch** — Move with the pad. Use **Attack**, **Off hand**, **Swap**, **Reload**, **Dash**, **Jump** and the four numbered consumables. Tap the nearby action prompt to interact or **Shared bag** to manage equipment.
- **Controller** — On a standard browser gamepad, move with the left stick or D-pad and aim with the right stick. Use the combat buttons in the table below. In a menu you opened, move with the D-pad, confirm with **A** and close with **B** or **LB**.
- **Auto** — Follow P1 through doors, fight, reload, heal and collect nearby loot. Move or attack to take over.

Keep the host's game tab visible while friends join. Guests can tap **Play game** if the browser blocks playback. If a direct connection fails in both directions, switch either device to a different network and reopen the invite.

Use **Enable sound** to hear the game as a guest. The host streams the shared view over WebRTC at up to 60 fps, using a 720p to 1080p canvas fitted to the host’s display. A busy desktop host can step down to 720p to keep movement smooth. Mobile hosts use 720p. Actual quality depends on the devices and available bandwidth. [Networking and service requirements](web/README.md)

### Shared bag

Press **Tab** or **X**, or choose **Shared bag** in browser co-op. The left panel shows the player who opened the bag. The grid on the right holds the party’s spare equipment, potions, materials and loose ammunition.

- **Sort together.** P1 through P4 can drag different items around the grid at the same time. A colored player number follows each drag. The first player to grab an item controls it until they let go. If someone fills your destination first, your item stays in place.
- **Manage your guard.** Only the player who opened the bag can change their equipment, assign consumables, turn pages, craft or close the panel. Each player has two personal weapon sets and four private shortcuts. Only your own shortcuts appear on your screen, including beside the shared bag. Each drink, reload or craft uses the shared supply.
- **Pass gear to a teammate.** Remove the item and close the bag. Your teammate can then open it and equip the item. When a guest leaves, their acquired gear returns to the bag. A new run clears the bag and the party’s gold.

## Controls

Enabling **Autoplay** in the guild opens the board and waits for you to pick a quest. In Solo or as P1 on a touchscreen, tap **Autoplay** at the bottom right to let the guard fight and loot chests. Solo autoplay moves through doors automatically. In co-op P1 confirms the door and guests on **Auto** follow automatically. Landscape gives the largest view. Tap **Stop auto** or the playfield to take over. Taking control with a keyboard or controller, opening Training Tools, leaving the game tab and dying also stop autoplay. After returning to the guild, tap **Autoplay** to start it again.

Tap **Inventory** at the bottom left to pause autoplay and change equipment. Tap an item, choose **Main hand**, **Off hand** or **Equip**, then tap **Close** to resume. Select a worn item and tap **Remove** to stow it. Opening a chest keeps both hand slots intact whenever either hand is occupied.

During autoplay, the guard fights with the equipped weapon, reloads from the backpack and switches to an owned blade when ammunition runs out. After finding the lightning book, the guard casts short bursts of lightning while closing in or lining up a two-handed weapon. A free hand can cast during a slash or a pistol shot. Each regular burst costs up to 12 mana and can stop early for a ready two-handed attack.

When surrounded, the guard dashes toward a clear landing, then checks for pursuers after the normal cooldown. If at least two remain close, the guard can dash again. Autoplay drinks from wells when any living party member needs HP or mana. After combat it breaks barrels, crates and urns and collects loose coins. At a trader it pauses for four seconds. Tap **Trade** to pause play and shop. Closing the shop resumes the route. Autoplay never buys or sells anything on its own. In Solo it visits each marked house after clearing the street and looting any chest. It collects the equipment from racks and altars into the backpack while keeping your current loadout. To try the optional house in the guild first in Solo, tap the shield marker while autoplay is off. The guard visits the Watchman’s Hut, collects the equipment from its rack and resumes the regular route.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Move | WASD or arrow keys | Left stick or D-pad |
| Run by default, switch pace | Caps Lock | Hold RB to switch temporarily |
| Toggle unlimited HP, ammunition and mana | L | — |
| Sprint at triple run speed for 4 s after a Crystal Staff hit | Automatic | Automatic |
| Dash through enemies | Shift | LT |
| Switch between weapon sets I and II | E | — |
| Jump, then jump again in midair | Space, then Space | L3, then L3 |
| One-handed combo or two-handed heavy cut | Left click | A |
| Fire the main hand or off hand | Left click or right click, respectively | A or X, respectively |
| Direct main-hand attack | Left click opens with the main hand when equipped | R3 |
| Off-hand attack or two-handed melee heavy attack | Right click | X |
| Block with an equipped shield | Hold right click (left click with staff) | Hold X (A with staff) |
| Thrust with a compatible weapon | Middle click | Y |
| Lift a barrel or a nearby regular enemy, standing or prone | Q in combat | — |
| Throw a captive or a barrel at the ground under the cursor | Q again or left click | A |
| Keep kicking a prone enemy | Hold left click | Hold A |
| Kneel to stake a fallen zombie or hammer a stake through a knight’s armor | Left click | A |
| Reload while standing, walking or running | R | B |
| Open or close inventory | Tab to open, Tab or Esc to close | — |
| Drink or throw the assigned consumable | 1–4 or tap a slot | — |
| Open or close the recipe book | J or **Recipes** in the inventory | — |
| Open or close the nearby Workshop | I | LB |
| Toggle Relaxed and Combat stance | C | Back / View |
| Cast chain lightning, breathe fire or heal allies with a staff | Right click | X |
| Start getting up while grounded | K | B |
| Open or close training tools | V | Menu/Start |
| Search, trade, loot, drink or use a door | F | RT |
| Toggle the shared bag in browser co-op | X or **Shared bag** | — |
| Restart the room while everyone is alive | Backspace | Menu/Start |
| Navigate a menu and confirm | Arrows or Tab, Enter | D-pad, A |

The Training Tools button also opens the panel with the mouse. The panel selects an attack, equipped weapons, a target and incoming hit severity. It also displays shortcuts and shares the current player and opponent states with the HUD.

**Learning magic.** Each staff grants its own spell while equipped, even before you find a book. Casting from the palm requires the lightning book. The first reward chest you loot in a house or on a street contains a blue lightning book alongside the normal gear. You can search the equipment chest on Lantern Row, clear the combat house on that street or claim a later reward. Taking the loot teaches **Блискавка** (lightning) for the rest of the run, including room restarts.

**Staves** fit only in the off hand. All three have green names. All three recipes are available from the start. In a safe room, combine two iron ingots with a ruby, a crystal or sage. The Wise Woman’s altar still opens after you defeat the street 5 portal boss. Havel buys spare staves for 18 gold each. He does not stock new staves. To try advanced weapons early in training, toggle cheats with **L** before opening **V → Loadout**. Press **RMB** or gamepad **X** once to cast. All three spells have a two-second cooldown. Ruby and Crystal cost 30 mana each. Emerald costs 15.

- **Emerald Staff** — At the sound of Renewal, the caster and all living allies within 600 pixels of the caster’s feet recover full health. The wave pushes enemies away and stuns them for one second without dealing damage. It can interrupt the Sovereign even during Whirlwind.
- **Ruby Staff** — Aim with the cursor and steer the fire up, down or behind you throughout the cast. The ruby glows during the windup and the guard exhales a widening jet for 0.96 seconds. The guard opens his mouth as the flame starts. Each of four pulses deals 40 base damage to every enemy touched by the current jet. You can move during the breath.
- **Crystal Staff** — A single thick bolt fires from the blue crystal. At release the bolt strikes the nearest living enemy in the room, even behind you or in another lane. Each jump selects the closest remaining enemy to the last one, for up to three distinct targets. Each hit deals 160 base damage and knocks survivors down. A summoner’s barrier can absorb its own hit, but the bolt keeps jumping. Thunder sounds once at the first impact.

The red **HP** meter shows current and maximum health from the start. In co-op, the blue **Mana** meter is always visible below it. In Solo, it appears when you learn lightning, equip a staff or wear the Mana Amulet. You start with 90 mana. Lightning from the palm costs 6 per pulse every 0.25 seconds. A cast interrupted before release costs nothing. Mana carries between rooms and never regenerates on its own. A successful finisher restores 30 mana. The Tesla Gun uses cells only.

Press **L** during play to toggle cheats. While **Cheats ON** is visible, the player has full HP and mana and can fire any gun, including the Tesla Gun, without reloading. The mode lasts across rooms and restarts. Press **L** again to return to the actual magazine counts and normal resource use. Casting still requires a spell or staff and respects cooldowns.

Running is on by default. **Caps Lock** toggles walking and running. The HUD shows the current setting. Holding **RB** temporarily reverses it.

When the **Crystal Staff** hits an enemy or the practice target with chain lightning, you automatically move at three times normal run speed for four seconds, leaving a short blue trail. The timer runs even while standing still. Each successful cast refreshes it once. Stowing the staff or letting the timer expire restores your selected pace. Misses, scenery hits and fully blocked bolts grant no sprint. You can still attack, take damage and collide with enemies during a sprint.

Pressing **Shift** or **LT** immediately cancels a swing, gun burst or cast and dashes in the movement direction, or along the current facing when stationary. The 0.18 s dash passes through enemies and grants immunity. Walls and intact props stop it. Its 0.6 s cooldown starts on activation. Holding Shift neither repeats the dash nor activates sprint.

Hold **LMB** (A) to fire the two-handed **Ember Rifle** or a main-hand **Ember SMG**. Hold **RMB** (X) for an off-hand SMG. Both SMGs can fire together. Each fires ten times per second, with the pistol sound triggered once per round. When firing stops, the main-hand gun lowers. The off hand keeps a one-handed weapon raised with the same elbow bend as a readied sword, even while idle or running. The **Ember Pistol** fires once per press. Each hand has its own cooldown. If the main hand is empty or carries a shield, **LMB** also uses the off-hand gun or blade. Moving down keeps your normal attack, including **S + LMB**. Use the cursor to aim firearms, including diagonally across the arena. The Tesla Gun and Crystal Staff choose targets automatically. Gunfire follows the visible shot from the muzzle. You can hit the head, body and each leg down to the toes, even across the street or while jumping. Melee cuts can reach enemies up to 48 units above or below your lane if they are within blade reach.

Pistol, SMG and rifle rounds leave bright, fast trails and push regular demons back. These weapons and the shotgun use [CC0 field recordings by Ben Jaszczak](content/audio/GUNSHOTS.md). Equip a two-handed **Ember Shotgun** through the inventory. Tap **LMB** (A) for one shell and wait for the pump to cycle before firing again. Each shell sends seven short-range pellets in a spread. A close target can take multiple hits from the same blast. The blast knocks regular demons down once, while the Ash Sovereign stays on his feet.

The two-handed **Crossbow** fires one bolt at a time. Press **R** to reload, even on the move. A hit on any of the five ordinary zombie types kills it permanently, including while it lies on the ground. The crossbow deals **42 base damage** to other targets. Knights can deflect bolts. Finish fallen knights and liches with a stake.

The two-handed **Musket** can appear before the first portal. Each shot deals **80 base damage** and knocks regular enemies down. Press **R** after firing to load a single round from the shared rifle ammunition stack.

The **Sawed-Off** fits either hand. Each press fires one shell of eight pellets in a wider, shorter cone than the Ember Shotgun. It fires the upper barrel first, then the lower barrel. Press **R** to refill from the shared shell stack.

Hold **LMB** (A) for one second with the two-handed **Railgun**. The gun keeps charging through hits and knockdowns while you hold the button. Release when the muzzle ring closes and the HUD says **Ready**. If you release at full charge while stunned, the gun fires once when you recover and raise it. Releasing early preserves the loaded charge. Each discharge uses one charge of **50 Tesla cells**. The white bolt hits every enemy along its path once, including targets overlapping the barrel. It deals 300 base damage through shields and wards. The Ash Sovereign and all three Gate Lords take triple damage, **900** before critical hits and phase modifiers. Solid cover stops the bolt. With friendly fire off, the shot passes through teammates. Reload with **R** after each discharge.

The two-handed **Ember Launcher** unlocks with the other advanced weapons. You can also find it in weapon chests. Tap **LMB** (A) for one grenade or hold it to fire every 0.75 seconds until the six-round magazine is empty. Each explosion deals 92 base damage on a direct hit and up to 92 damage to others within 165 units. It knocks down ordinary enemies, breaks nearby props and spares the shooter. The Sovereign resists knockdown. A lethal blast scatters the enemy’s equipment and body parts. They rest for 1.35 seconds before fading.

The **Hand Launcher** fits either hand. It fires the same explosive round and must be reloaded after each shot. The two launchers share the grenade stack. Both can scatter multiple enemies at once. Grenades, bullets and pellets hit the first visible barrel, crate or urn along their path, even across street lanes.

Hold **LMB** (A) with the two-handed **Flamethrower** to sweep a continuous jet across enemies and containers. It deals 9 base damage per pulse, consumes 10 fuel per second and can fire while moving or jumping. Select either new weapon from **V → Loadout** in the guild.

Press **R** or **B** to reload. You keep your pace while walking or running. At rest the guard kneels and will stand up to keep moving if you start walking. Dashing or taking a hit interrupts the reload before ammunition transfers. Hold the trigger through a completed reload to resume automatic fire. The HUD shows loaded ammunition and loose reserves.

| Weapon | Magazine | Starting reserve | Ammo type | Pickup |
| --- | ---: | ---: | --- | ---: |
| Ember Pistol | 6 | 112 | Light rounds | 40 |
| Ember SMG | 14 | 112 | Light rounds | 40 |
| Musket | 1 | 120 | Rifle rounds | 45 |
| Crossbow | 1 | 24 | Bolts | 10 |
| Ember Rifle | 30 | 120 | Rifle rounds | 45 |
| Ember Shotgun | 3 | 30 | Shotgun shells | 16 |
| Sawed-Off | 2 | 30 | Shotgun shells | 16 |
| Railgun | 1 × 50 cells | 70 | Tesla cells | 32 |
| Tesla Gun | 10 | 70 | Tesla cells | 32 |
| Ember Launcher | 6 | 16 | Grenades | 8 |
| Hand Launcher | 1 | 16 | Grenades | 8 |
| Flamethrower | 50 | 300 | Fuel | 100 |

The first gun of each ammo type grants its starting reserve once for the whole party. The pistol and SMG draw from the same stack. Reloading two guns fills the main hand first. Changing hands, weapons or rooms preserves your supply. A room or player reset restores starting supplies, excluding any starting rounds sold to Havel.

During a boss fight, running out of shots and usable reserves for a gun brings a matching ammo pickup near the player. Stowed guns count too. Each ammo type gets one outstanding pickup for the party. Walk over it to collect enough for at least one shot.

Hold a **Tesla Gun** trigger to lock onto the nearest enemy anywhere in the room. The arc jumps up to five times between enemies within 135 ground units of one another. It favors fresh targets and can return to earlier ones. Each pulse deals 8 base damage per enemy on first contact and 2 on each return. Hits refresh a half-second stun unless a ward or a protected boss action prevents it. One pulse uses one cell every 0.2 seconds, including all jumps. The arc retargets as you move, even if your cursor points away. With two guns you can release each trigger independently. Find the Tesla Gun in **V → Loadout** or equip it in either hand in the Workshop.

### Throwables, potions and recipes

**1** starts assigned to healing potions, **2** to mana potions, **3** to bombs and **4** to Molotovs. Each shortcut shows how many are left in the shared bag. In **Tab**, select any consumable and press a number or tap its numbered button. You can also drag the stack to the button. Select the same number again to clear it. Reassigning a bound item swaps the two shortcuts, and a binding stays in place when the stack runs out. Press **1–4** or tap the corresponding HUD icon during play. A red potion fills your HP bar and a blue potion fills your entire mana bar, including the extra capacity from the Mana Amulet.

The guard drinks once during the one-second animation. A hit or a change of quick item before the sip at 0.5 seconds saves the potion. A full health or mana meter also prevents spending the corresponding bottle. Autoplay looks for a safe opening at 60% HP or below, or at two thirds of maximum mana or below when a spell is available.

Aim at an enemy or a spot on the ground and press the assigned number. A throw spends one item when it leaves the hand. A hit during the windup saves it.

- **Bomb** deals up to 100 base damage in a radius of 175.
- **Molotov** ignites the ground for five seconds. Enemies in the flames take 15 damage every half second.
- **Holy water** deals 120 damage to undead and banishes fallen zombies and knights. Enter the church on village street 7 or in Lantern Walk, room 6 of the cemetery. Press **F** to take one free bottle from the altar per party. Father Elias sells more for 12 gold apiece.
- **Haste** gives the lightning staff’s triple movement speed for 30 seconds.
- **Titan** doubles your size and melee weapon damage, launches enemies, halves incoming damage and adds 25 percentage points to your critical chance for 30 seconds. Haste and Titan can run together. Each affects the guard who drank it.

Press **J** to open recipes directly, or open **Tab** and choose **Recipe book** (**Recipes** on touch). The book replaces the character and worn equipment on the left. The backpack keeps its layout, selected item and current page. Choose a recipe from the illustrated tabs. Check **Have materials** or press **F** in the open book to dim and disable recipes with missing ingredients. After each craft the book checks the remaining supplies and skips unavailable recipes. Each ingredient shows **held / needed**, so 6/6 casings and 0/1 gunpowder means you still need one gunpowder. Search sparkling scenery with **F** or **RT** to gather materials. You can craft whenever your character is alive and on solid ground, including during combat, portal waves and boss fights. In co-op, recipes use the party’s ingredients and put the result in the shared bag.

| Recipe | Yield | Cost per batch |
| --- | ---: | --- |
| Healing potion | 1 | 1 sage, 1 yarrow |
| Mana potion | 1 | 1 mint, 1 sage |
| Bomb | 1 | 1 iron ingot, 2 gunpowder |
| Molotov | 1 | 1 gunpowder, 1 yarrow |
| Haste potion | 1 | 2 mint, 1 sage, 1 yarrow |
| Titan potion | 1 | 1 ruby, 1 crystal, 3 yarrow |
| Light rounds | 12 | 6 brass casings, 1 gunpowder |
| Crossbow bolts | 5 | 1 iron ingot |
| Rifle rounds | 6 | 3 brass casings, 1 gunpowder, 1 iron ingot |
| Shotgun shells | 4 | 2 brass casings, 2 gunpowder |
| Tesla cells | 8 | 1 iron ingot, 1 mint |
| Grenades | 8 | 4 brass casings, 2 gunpowder, 1 iron ingot |
| Fuel | 50 | 1 gunpowder, 1 yarrow |
| Ruby Staff | 1 | 2 iron ingots, 1 ruby |
| Crystal Staff | 1 | 2 iron ingots, 1 crystal |
| Emerald Staff | 1 | 2 iron ingots, 1 sage |

Click **Craft** or use the arrow keys and **Enter**. Each batch consumes ingredients and updates the backpack or ammunition reserve immediately. Choose **Equipment** to return to the character. Within the inventory, **J** switches between the two views. If you opened recipes directly from the game, **J** closes the window. **Tab**, **Esc** or the close button returns to play from either view. When free, the guard plays the crafting animation once after closing the inventory.

### Aiming and the Workshop

With mouse input the guard faces the cursor and backpedals when moving away from it. Move the cursor past the other side of the guard during a melee swing to turn and hit in that direction. The same swing continues with its original timing and can hit each target only once. Front kicks keep their starting direction. During fire, pistol, SMG and spell aiming keep the arm extended. Moving the cursor over the guard holds the last aim direction. Bullets start at the muzzle and follow the aim direction.

The Workshop offers three heads, six hairstyles and a bald option, and independent beard, moustache and hair color choices. **Body Armor** equips the upper armor, one-piece belt and lower guard, and the matching helmet. Use **Helmet** to select another helmet or go without one. **Lower Body** independently selects trousers and integrated boots. Pick the same family in both body menus to preview a complete set.

Choose a falchion, dagger, pistol, SMG, Tesla Gun, Sawed-Off, Hand Launcher or empty slot independently for each hand. All three staves fit only in the off hand. The three shields fit only in the main hand. The Greatsword, Battle Axe, Musket, Crossbow, Ember Rifle, Ember Shotgun, Railgun, Ember Launcher and Flamethrower equip from the main hand and reserve the off hand. Each has a Training Tools loadout. The Workshop previews movement, crafting, double jumps and attacks available for the equipped weapons. Close the panel with **I**, **Esc**, **LB** or **B**.

The guild has no supply chest. Look for the guaranteed chest on Lantern Row or clear the house on that street for a reward. Press **F** or **RT** beside a chest to kneel and take its loot. The initial weapon pool contains the Dagger, Falchion, Greatsword, Ember Pistol, Ember SMG, Musket, Crossbow and Tesla Gun. Defeating the portal boss adds the Battle Axe, Ember Shotgun, Sawed-Off, Railgun, Ember Rifle, Flamethrower and both launchers. The same unlock applies to street and house chests, Havel’s weapon offers and the Workshop. Armor and amulets are available from the start. Chest weapons go into the backpack when either hand is occupied. With both hands empty, the guard draws the new weapon immediately. Each chest can be looted once.

## Town streets and houses

The [combat floor](docs/combat-space/01-floor.md) spans 368 units between the furthest and nearest foot positions. Markets have raised stands, bends and side passages. In a fight inside a home, circle the workbench. The [camera](docs/combat-space/02-layout.md) tracks feet on the street and keeps the living party in frame. Safe interiors stay on a single screen.

[Patrols](docs/combat-space/03-enemies.md) attack immediately. Some fighters come straight in while others move around the group or cut off your run. A front kick can still end a one-handed combo. Catch a [launched regular demon](docs/combat-space/04-impacts.md) with your blade for one extra lift.

Get close and press **Q** to lift a standing or downed enemy overhead. You can still walk. Point at the ground and press **Q** or left click to throw. Guests on touchscreens can tap **Lift / throw**. Brutes and bosses are too heavy. A surviving enemy stays down for three seconds. Hold left click nearby to keep them down with a series of soccer kicks or stomps. Each new series picks one move and repeats it until you stop. You can also press **Q** to lift them again.

In the cemetery, aim a throw into an open chasm to defeat the enemy. Jump across the short side. Smaller pits also leave a path around the edge. A fall costs up to 24 HP before armor. Survivors reappear on their own last safe patch of ground while the rest of the party keeps moving.

Choose **Demon village** on the guild board to reach **Lantern Row**. The first four streets have patrols. All enemies in a street or house engage as soon as you enter, including those off screen. Summoners close to casting range and melee fighters strike as soon as they can reach you. The portal on **street 5** releases 10–15 demons at 1.5-second intervals. All four street fighters use a one-handed falchion. Some carry a buckler and briefly guard against a swing or an aimed gun. Strike from behind or wait for the shield to drop. The gladiator with a metal brow band and the smith in a leather apron are fiends with 54 HP. The fast imp with a broken horn has 40 HP. The one-eyed butcher has 88 HP. The HUD tracks your kills. Defeat the entire wave to summon the **Ash Sovereign**, a larger armored Brute with **600 HP**. He can strike with the axe haft at point-blank range. Watch the phase indicator by his health bar.

- **Phase 1**. The Sovereign lowers his shoulder and sprints along the arrows. Sidestep the charge to avoid 27 damage and knockback. In melee, a filling gold ring warns of **Whirlwind**. He winds up for **0.5 seconds** and spins in place. The blade throws you backward and knocks you down. A partial block reduces the damage, and a full block stops the knockdown as well. During the windup and spin ordinary hits still deal damage. Only the Emerald Staff’s Renewal can stun him then.
- **Phase 2** begins at **400 HP**. He bounds backward up to 200 pixels, drawing heat into his mouth. He aims at your lane as he lands. Sidestep the glowing line or dash across it before the jet reaches you. Each breath reaches up to 430 pixels from his mouth and deals 24 damage once. Walls and barrels shorten his retreat. Whirlwind now sends him charging twice, even if the first pass connects. Watch the new arrows when he turns. Each pass deals **16 damage** at most once. Counterattack during his **1.25-second** recovery. Whirlwind then goes on cooldown for **7 seconds**.
- **Phase 3** begins at **200 HP**. He keeps the double Whirlwind. If his regular shoulder charge misses and he has room to turn, he can brace again, aim a second charge at your new position and sprint back. Watch the new arrows before sidestepping again.

When the portal collapses, a reward chest lands in the middle of the street. Walk up to it and press **F** or **RT** to take a random weapon from the full weapon pool. Continue east past the portal and press **F** or **RT** at the exit to advance.

**Street 10** has a second portal. Five swordsmen emerge together at 0, 10, 20, 30 and 40 seconds, even if earlier enemies are still alive. A Brute accompanies each group except the third, which brings the Ash Sovereign. The HUD counts down to the next wave.

Just after the 25th swordsman, one of three **Gate Lords** arrives. Restarting the street keeps the same boss. His health bar takes priority over the Sovereign's. Defeat all 31 enemies to break the portal and finish the contract. The party automatically runs off screen and returns to the guild.

- **Kragmol** has 4,410 HP. Dodge the hook or dash away during the cleaver windup. Land three melee hits to interrupt a grab before he throws his victim. Move as soon as the eye locks. Shackles hold for five seconds in solo. In co-op, a teammate must break the ring while another player is alive. At 15% HP he runs, attacks and casts twice as fast.
- **Velzar** has 2,800 HP. Run out of range to break his drain. Two fragile doubles copy his health bar once per fight. His four teleport strikes always connect. Break the three crystals to stop his statue from healing. At 15% HP he blinks frequently, halves incoming damage and deals 30% more damage with his abilities.
- **Gornox** has 5,390 HP. Sidestep the furnace jet and the burning trails from his three heated sword swings. Run against the magnetic pull to escape the blast. After the larger overheat explosion, attack the open furnace for triple damage for five seconds.

The final phase starts at 15% HP. Gornox keeps his normal furnace cycle throughout the fight. Each additional player present at spawn adds 80% of the solo HP. Each lord has his own death animation.

On patrol streets beyond the first portal, ordinary fighters travel with increasingly large groups of elites. The boss bar follows the closest living Sovereign. Clear the whole patrol, including reinforcements and summoned fiends, to open side houses. You can take the east gate earlier.

| Street | Sovereigns | Brutes | Summoners |
| --- | ---: | ---: | ---: |
| 6–7 | 0 | 1 | 1 |
| 8 | 0 | 2 | 1 |
| 9 | 0 | 2 | 2 |

The run seed determines street layouts, enemy positions and loot locations. Spikes and pits are disabled throughout town.

The guild’s shield-marked door leads to the Watchman’s Hut. Later streets rotate between ten districts from run to run. Each district has its own street and workshop, with interiors that fit on one screen.

**Jump onto furniture.** Line up with the object, move toward it and press **Space**. Press **Space** again near the top of the arc to jump directly onto the tall stack of rugs on Linen Lane or the hay wagon on Pine Path. You can also use the cloth bundle or bale as a stepping stone. Landing restores both jumps. Walk past the rim to drop back to the floor.

Hearth Hall and streets 1 and 2 have only regular fighters. On streets **3 and 4**, the second sentry is a **summoner** and the fifth is a **Brute** with **280 HP**. The Brute fights with a two-handed axe. Its wooden haft can catch you at point-blank range. Watch for these two openings.

- **Charge** — When he braces low and arrows appear on the ground, move across his path. He sprints in a straight line. A collision deals 20 base damage and knocks you back. Solid obstacles stop him.
- **Fire breath** — He leans back and draws sparks into his mouth, then exhales a widening jet. Move out of the lane or get behind him. The flames deal 18 base damage once per breath. A stagger can interrupt either special attack.

Wounded enemies have a thin red health bar above their heads. The **summoner** also has a blue bar showing his remaining mana. Look for his hood, copper-bound horns and crystal staff in street patrols and guarded houses from street 3 onward.

When you close in, the summoner turns his back and sprints in one direction until he is 340 pixels away or his escape is blocked. He then has to complete 3–4 staff spells before he can run again. An interrupted cast does not count. He pauses for 0.85 seconds after summoning and 0.45 seconds after a fire pillar.

The summoner starts with **100 mana**. Spells cost mana when they start, even if interrupted. Each fallen ally sends a spark to the nearest living summoner’s staff, restoring **25 mana** when it reaches the crystal. Each caster has independent spells, barriers and cooldowns. Waiting never replenishes mana.

- **Summon** costs 15 mana. A violet pentagram brings in a fiend. Up to four summoned fiends can be alive at once. They keep fighting after the mage dies.
- **Fire pillar** costs 12 mana. After a successful summon the mage marks the ground beneath you with an orange ring. Move out of the ring within 1.25 seconds to avoid 16 base damage. Staggering the mage before release interrupts either ritual.
- **Barrier** costs 15 mana. A hit from at least 180 pixels away triggers a 1.5-second ward against ranged attacks, including the triggering shot. Close-range shots and melee strikes get through. The ward has a 5-second cooldown.
- **Teleport** costs 20 mana. Within 145 pixels, the summoner can interrupt a ritual and blink away every 3 seconds. He can teleport between spells but keeps running once he starts a retreat.

- **Wells** glow blue on streets 1, 4, 7 and every third street thereafter. Approach the water and press **F** or **RT** to restore full HP and mana to all living party members. Each well works once. It stays available if everyone alive is already at full HP and mana.
- **Houses** have a brass house marker above the door. The shield in the guild marks the Watchman’s Hut. On a street, clear the patrol to enter any marked house. Press **F** or **RT** at the door. Inside, a single central door serves as both entrance and exit. In a combat house, defeat the four guards and any reinforcements to unlock the equipment chest and reopen the door. Loot the chest before returning outside. Each combat house opens only once.

- **Watchman's Hut** is available in the guild immediately. It returns on street **9**. Look for a shield over the door. Walk left to the rack and press **F** or **RT** to take an Oak Buckler, a Falchion and an Ember Pistol.
- **Smithy** appears on street **3**. Clear the street and enter the door marked with an anvil. Press **F** or **RT** at the stand on the right to take a matching helmet, body armor and legwear. The stand offers the first available full set that beats the party's lowest equipped armor total, excluding shields. See the [armor table](#armor-protection) for the upgrade order. At the cap, the stand offers a spare Blacksteel set before the first portal or Forge after it. Upgrades go on the guard who collects the set. Spare pieces go in the backpack.
- **Wise Woman's House** appears only on the portal street, **street 5**, and opens after the boss falls. A crescent marks the door. Press **F** or **RT** beside the altar on the right to take the staff it displays. Each house rolls a Ruby, Crystal or Emerald Staff once. You can revisit the hut, smithy and altar, and their stands stay empty after looting.
- **Trading houses** replace combat houses on village streets **2 and 6**. The gold coin over the door marks a safe interior. The central door stays open for your return. Approach Havel, the shopkeeper with the swaying scales, and use **F** or **RT**. Two matching backpacks appear side by side. Havel’s is on the left and the party’s is on the right. Purchases and sales change the party’s gold balance. Double-click an item or drag it to the opposite side to buy or sell it. You can also select the item and tap the price button. On a controller use **X** to switch sides, the D-pad to browse and **A** to confirm. Each trader offers one piece of protective gear (shields join the pool after the portal), one weapon, two distinct ammunition bundles, both potions and one amulet. Drag a backpack item to an empty space on the right or drop it onto an item of the same size to swap their positions. Right-click a stack in your backpack to sell all available units at once. The sell button, double-click and drag sell one unit at a time. To undo a sale, drag the teal item back from Havel’s grid before closing the shop. You pay exactly what he gave you, including for a whole stack. Equipped items, loaded rounds and the base outfit stay with you. You can revisit his house until you leave the street.
- **Search** the sparkling travel pack and herb basket in the guild or the marked objects in houses and on streets. Stand by the curb beneath the sparkle and use **F** or **RT**. The guard kneels and picks up the item at the same moment as when looting a chest. If interrupted before the pickup, you can try again. Search both outdoor glints on every street from **1 to 4** to gather enough materials for all three staff recipes. Street 1 guarantees two ingots, street 2 sage, street 3 two ingots and a ruby, and street 4 two ingots and a crystal. These guaranteed supplies cover all three staff recipes before the portal. Other sites roll iron ingots, gunpowder, brass casings, sage, mint, yarrow, a ruby (2.5%) or a crystal (2.5%). Returning or restarting keeps the site searched. A pickup sound plays and the item icon, name and quantity float above the guard. Chest rewards appear in separate rows. Walk over loose ammunition and coins to collect them without stopping.

After Lantern Row, each patrol street has a **36%** chance of a bonus equipment chest. Press **F** or **RT** to collect a weapon from the same pool and receive a helmet, body armor or leg set. Armor upgrades from a chest equip immediately. Purchased armor enters the bag first. When the shop closes, the buyer tries the upgrades still held from that visit. Both checks compare total protection, including sets that the new pieces can complete with gear in the bag. Only a higher total triggers a change. Replaced pieces return to the backpack unless they belong to the default outfit. These chests favor missing armor and stay looted when you return.

Press **Q** beside a barrel to lift it overhead. Move, aim and press **Q** or left click to throw it. A regular barrel knocks foes down for 38 damage. About 30% of barrels are red powder kegs with a skull. They explode on impact or when damaged, including by another blast. The [powder blast](content/audio/POWDER.md) reaches 215 units and deals up to 125 base damage. The grenade launcher reaches 165 and deals up to 92.

Break wooden barrels for a **65%** chance of loose ammunition. Walk over the glowing pickup to collect it. Chests have a **90%** chance to add ammunition directly to the backpack. **Tab** shows one movable stack per ammo type. Select the stack to see compatible guns and its exact count.

Multiple demons can attack together or circle behind you. Push them into each other, the walls, barrels and urns. Blades, bullets and magic can also break the props. Each barrel, crate and urn drops **10 gold** once. Walk or run over the pile to pick it up. The party keeps its gold across room changes and room restarts until the next run. A single swing can damage several demons and break props. Only the first contact briefly pauses the swing. If you are already running, you keep full speed through the swing and impact.

### Weapon sets

Press **E** to switch both hands between **I** and **II**. Open **Tab** and select a set to edit it. On touchscreens, tap **Set I** or **Set II** in the inventory. Each player starts with a dagger in set I and empty hands in set II. Equipping or removing a weapon updates the selected set automatically. Armor, amulets and all four consumable shortcuts stay the same.

Each weapon in either set belongs to that set until removed. It stays out of the shared backpack and cannot be sold or equipped by someone else. Remove it from the set to return it to the bag. To carry the same kind of weapon in both sets, find a second copy. Each gun keeps its own magazine. Both sets survive room changes and reset on a new run.

Changing equipment interrupts your current action immediately, including a buffered attack, burst, cast or reload. You keep your jump trajectory, current hit reaction and weapon cooldowns.

A dagger deals **3 damage** per hit in either hand, or **6** on a critical hit.

**Critical hits** deal **double damage** and display **CRIT!**. Each player has a **5%** base chance per enemy with a blade, gun or spell. Wearing the **Critical Medallion** raises your chance to **25%**. Shotguns roll once per target per shell. Tesla and lightning share one roll per target every 0.6 seconds.

Only a lethal critical triggers an automatic finisher and restores **10 HP and 30 mana** to the attacker. A grounded melee strike can flow into a protected finishing move. Projectiles, spells, attacks in the air and additional targets in a single swing resolve immediately. The victim animations alternate between a severed head and a severed forearm. The body, part and weapon disappear one second after settling. Severing a limb or head and lethal grenade blasts leave blood spray and pools that fade with the remains.

While all players are alive, **Backspace** restarts the current room with the same layout and restores health, mana, ammunition, enemies and breakable objects. The west passage of a street returns to the guild with your current health, mana and gear. Choose **Resume** on the board to return to the same street.

Select **Main** in `game/Main.tscn` to tune movement, the input buffer, combo kick chance, dash, finishers, hitstop and camera shake. Select **CryptEncounter** to tune the portal, spawn interval, wave size, population cap, boss health, demon types, health, damage, pursuit, recovery, critical chance, finisher timing and knockback.

## Inventory

Press **Tab** to pause anywhere in town. The left panel shows your current outfit, HP and the party’s gold. Weapons occupy separate cells. Ammunition, potions and materials stack by type. Additional 10 × 6 pages appear as needed. Double-click a one-handed weapon to fill a free compatible hand first. To choose a hand yourself, click the item once and select the destination hand. Drag items into compatible slots, drag between hands to swap single-handed weapons or right-click to equip or remove items. **Sort** groups the available items by category and grade. The base tunic and trousers take no backpack space. Removing other armor or trousers restores the matching base piece and leaves the other slot alone. You can switch gear even during an attack or reload. The interrupted action ends as soon as you equip the new item.

Look for the colored Roman numeral on equipment in your backpack and at Havel’s shop. The four grades are **I Common**, **II Fine**, **III Rare** and **IV Epic**. Compare armor within its slot and inspect weapon damage, magazine capacity, shot interval and spell effects before equipping. Standard weapon prices by grade are 12, 16, 32 and 36 gold. Shields and armor have separate prices.

Each trading house stocks exactly one amulet for **36 gold**, starting on street 2. Both types are equally likely. The party shares this single copy. Once purchased, it stays sold when anyone reopens the shop or returns to the house. The next trader has a fresh amulet. Equip the amulet or leave it in the bag for a teammate.

- **Mana Amulet** doubles maximum mana from **90 to 180**. One mana potion fills all 180 points. Equipping or removing it preserves the fraction of mana remaining, rounded down. Wells fill the entire pool. Spell costs and finisher rewards stay the same.
- **Critical Medallion** raises your critical chance from **5% to 25%**. The damage multiplier stays at ×2.

Take a guaranteed **Oak Buckler** from the Watchman’s Hut in the guild. After the portal, check Havel’s stock for an **Oak Buckler**, **Griffin Shield** or **Ram Shield**. Each shield stays ready in the main hand. Hold **RMB** or **X** to block attacks from the front. With a shield and any staff, hold **LMB** or **A** to block so **RMB** or **X** can cast. Release to attack or cast. To keep a sword and shield ready, equip the shield in the main hand and a falchion in the off hand of the same set.

The Workshop and Training Tools follow the weapon unlocks. Enabling cheats with **L** opens the entire training list. Dual copies require two weapons of the same kind. Equipped copies become available in the backpack when you swap them out or unequip them. Each chest adds a copy of its reward. The guard draws a chest weapon only when both hands are empty. Items and their positions persist between rooms for the current run. **Tab**, **Esc** or the close button resumes play.

### Armor protection

The inventory adds up the protection of the pieces you wear, including mixed sets. You start in a shirt without a helmet, for 0% protection. For both bodies, chests, Havel and the smithy offer **Hauberk**, **Scale** and **Blacksteel**. Clearing the first portal unlocks the **Forge** set. The Workshop follows the same unlock for Forge.

Wearing the matching helmet, body armor and legwear adds **5 percentage points** of armor. The inventory total includes this bonus. Each player earns it independently. Starter clothes are excluded.

| Family | Body | Legs | Helmet | Complete set (includes +5%) |
| --- | ---: | ---: | ---: | ---: |
| Bone (cemetery) | 17% | 5% | 5% | 32% |
| Hauberk | 18% | 6% | 6% | 35% |
| Scale | 22% | 6% | 6% | 39% |
| Blacksteel | 26% | 8% | 8% | 47% |
| Forge | 27% | 9% | 9% | 50% |

Any equipped shield adds 20 percentage points of passive armor. A successful frontal block adds 30 more. A full Forge set and a raised shield stop 100% of a frontal weapon hit. Attacks from behind, spells and fire bypass the active block but still meet passive armor.

## Attacks and movement

Floating numbers report HP lost per target. Red numbers show incoming damage and gold highlights hits of 20 or more. The straw target shows the intended damage of each hit.

Once a hit interrupts your guard, more hits can still hurt or kill you, but they cannot restart the stun. You keep this protection for **one second after regaining control**, giving you time to dash, block or fight back.

With a single one-handed weapon in Combat, the empty arm follows the relaxed swing while the equipped hand stays ready. This works with a weapon in either hand.

The guard returns to Relaxed after **1 second out of combat**, even while walking, running or moving the cursor. Attacking or taking a hit readies the guard immediately. Holding a trigger keeps the weapon raised. You can still switch stances with **C** or **Back / View**.

The third hit of a completed one-handed melee combo has a **5% chance** to become a front kick in place of the overhead cut. The roll happens once when that hit starts. The kick deals five base damage and sends the enemy stumbling back. Directly selected attacks, shooting, changing weapons mid-combo and airborne attacks skip this roll.

With two blades, repeated combo input links a main-hand slash to an off-hand reverse slash and a main-hand overhead slash. Both hands can attack during a jump with their usual inputs. The guard keeps moving and can land while the swing finishes.

The Greatsword and Battle Axe use one heavy cut. **LMB** and **RMB** trigger the same shoulder-led swing. The airborne version uses a shorter clock. Both hands stay on the grip through contact and recovery.

All firearms can begin or continue firing in a jump or double jump. The guard keeps a focused expression until the last held trigger is released. Move away from the cursor and jump to leap backward while keeping your aim. Press jump again during ascent, at the apex or on descent to jump a second time. You can steer the second jump without restarting an attack or burst.

| Training shortcut | Action |
| --- | --- |
| 7 / 8 / 9 / 0 / [ / ] | Light hit / stagger / ground knockback / airborne knockback / knockdown / fatal hit |
| T | Switch between straw and the sparring guard |
| Y / O | Apply the selected hit to the sparring guard / the player |
| U | Reverse the direction of direct hits |
| H / Backspace | Heal living combatants in place / reset training when the party is alive |
| B / N / M | Toggle hitboxes / skeleton / combat effects and sound |
| P | Cycle simulation speed between 100%, 50% and 25% |

Open `actors/ember_guard/review/EmberGuardReview.tscn` and run the scene with **F6** to inspect seven grip checks, three anatomical fittings, three knee studies, ten diagnostic poses and the five original stances. [Design and art registration](actors/ember_guard/DESIGN.md)

The archived gameplay review shows eight-way movement, attack depth, jump, equipment and the former Watch Crypt encounter. [Gameplay Pass 07](docs/reviews/ember-guard/gameplay-pass-07/README.md) · [Full Ember Guard visual review](docs/reviews/ember-guard/README.md)

## Verification

Run `node --test ci/guest_controls.cjs ci/coop_motion.cjs` to check guest input, packet reordering, loss, roster changes and transport fallback. After exporting the **Web Playtest** preset, run `ci/stage_web.sh build/web` to include the start screen and co-op assets. Serve the directory over HTTP on localhost. From the repository root, run `npm ci --prefix ci` and install Chromium with `ci/node_modules/.bin/playwright install chromium`. Run `node ci/browser_coop.mjs http://127.0.0.1:8786/` against a server on that port to verify an invite, two sessions, simultaneous backpack sorting, equipping shared gear and disconnection. The workflow can also check this on Pages using **verify_live_coop**.

```sh
godot --headless --path . --import
godot --headless --path . --quit-after 60
godot --headless --path . --script tests/verify_ember_guard.gd
godot --headless --path . --script tests/verify_ember_guard_motion.gd
godot --headless --path . --script tests/verify_ember_guard_reactions.gd
godot --headless --path . --script tests/verify_ember_guard_polish.gd
godot --headless --path . --script tests/verify_guard_plane.gd
godot --headless --path . --script tests/verify_ember_guard_equipment.gd
godot --headless --path . --script tests/verify_guard_stances.gd
godot --headless --path . --script tests/verify_ember_guard_appearance.gd
godot --headless --path . --script tests/verify_ember_guard_attack_depth.gd
godot --headless --path . --script tests/verify_guard_armor.gd
godot --headless --path . --script tests/verify_guard_helmets.gd
godot --headless --path . --script tests/verify_guard_jump.gd
godot --headless --path . --script tests/verify_guard_air_attacks.gd
godot --headless --path . --script tests/verify_guard_close_combat.gd
godot --headless --path . --script tests/verify_guard_spellcasting.gd
godot --headless --path . --script tests/verify_mana.gd
godot --headless --path . --script tests/verify_guard_ranged.gd
godot --headless --path . --script tests/verify_launcher.gd
godot --headless --path . --script tests/verify_blast_remains.gd
godot --headless --path . --script tests/verify_guard_reload.gd
godot --headless --path . --script tests/verify_inventory.gd
godot --headless --path . --script tests/verify_skeleton_swordsman.gd
godot --headless --path . --script tests/verify_watch_crypt.gd
godot --headless --path . --script tests/verify_party_combat.gd
godot --headless --path . --script tests/verify_coop.gd
godot --headless --path . --script tests/verify_guest_interaction.gd
godot --headless --path . --script tests/verify_party_autoplay.gd
godot --headless --path . --script tests/verify_party_bag.gd
godot --headless --path . --script tests/verify_party_menus.gd
godot --headless --path . --script tests/verify_room_enemies.gd
godot --headless --path . --script tests/verify_courtyards.gd
godot --headless --path . --script tests/verify_grapple.gd
godot --headless --path . --script tests/verify_chasm.gd
godot --headless --path . --script tests/verify_contracts.gd
godot --headless --path . --script tests/verify_zombie_recovery.gd
godot --headless --path . --script tests/verify_lich_rifts.gd
godot --headless --path . --script tests/verify_survivor_doors.gd
godot --headless --path . --script tests/verify_flanks.gd
godot --headless --path . --script tests/verify_impacts.gd
godot --headless --path . --script tests/verify_kragmol.gd
godot --headless --path . --script tests/verify_gate_spells.gd
godot --headless --path . --script tests/verify_town.gd
godot --headless --path . --script tests/verify_smithy.gd
godot --headless --path . --script tests/verify_brute.gd
godot --headless --path . --script tests/verify_shields.gd
godot --headless --path . --script tests/verify_ruby_staff.gd
godot --headless --path . --script tests/verify_scavenging.gd
godot --headless --path . --script tests/verify_trade.gd
godot --headless --path . --script tests/verify_recipes.gd
godot --headless --path . --script tests/verify_crafting.gd
godot --headless --path . --script tests/verify_potion_use.gd
godot --headless --path . --script tests/verify_throwables.gd
godot --headless --path . --script tests/verify_titan_melee.gd
godot --headless --path . --script tests/verify_drinking.gd
godot --headless --path . --script tests/verify_player_actions.gd
godot --headless --path . --script tests/verify_dynamic_combat.gd
godot --headless --path . --script tests/verify_autoplay.gd
godot --headless --path . --script tests/verify_autoplay_escape.gd
```
