# THENGA · The five-yard route

[**Download the Windows installer**](https://github.com/nithinp1/Thenga-game/releases/download/v0.6.1/THENGA-0.6.1-Setup.exe) · [Portable ZIP](https://github.com/nithinp1/Thenga-game/releases/download/v0.6.1/THENGA-0.6.1-Windows.zip) · [Releases](https://github.com/nithinp1/Thenga-game/releases) · [Controls](HOW-TO-PLAY.txt)

![THENGA and the five playable yards in Alappuzha](THENGA-Route.png)

Climb a swaying palm in Alappuzha, cut a tender coconut and catch it in
your left hand. From the crown, the basket looks small. The scooter is
expensive. Babu Chettan has chosen this moment to read his newspaper.

On **Windows x64**, run the installer and open THENGA from the Start menu.
For portable play, extract the whole ZIP and keep `thenga_link.dll` beside
`THENGA.exe`. Press **W** for offline solo or **M** for a private room
with up to four players. Everyone should use **v0.6.1**.

## Pick a yard

Use the arrows on the title screen or in the host's lobby to choose where
to start. Each palm carries **nine coconuts and three dry fronds**. The
letter on its label matches a counter in the corner. On foot, **F** with
empty hands faces an unfinished palm.

| Level | Palms | Solo order | Crew order | Watch for |
| --- | ---: | --- | --- | --- |
| 01 · Mango Court | 2 | 3 per palm | 6 per palm | A hive and a squirrel |
| 02 · Ferry Landing | 2 | 2 per palm | 4 per palm | A squirrel at the first trunk |
| 03 · Coir Lane | 3 | 2 per palm | 3 per palm | Ribbons warning of gusts |
| 04 · Monsoon Garden | 3 | 3 per palm | 4 per palm | Gusts on every palm |
| 05 · Festival Grove | 4 | 3 per palm | 4 per palm | All three hazards at dusk |

Circle a hive with **A / D**. For a striped squirrel, go around the back
or hold **Space** until it runs past. When the wind picks up, brace until
the warning clears. Press **Space** during a slip to recover.

Every palm needs its own target. Crew members share each tree's progress.
Extra coconuts earn money but cannot fill another palm's counter.
When everyone is back down with empty hands, the host presses **R** on
the receipt to take the whole room to the next yard. A wipe retries
the same yard. After Festival Grove, the route loops back to Mango Court.

See the [illustrated co-op guide](THENGA-Field-Guide.png) for the room-code steps and controls.

## Your crew

![Eight THENGA skins](THENGA-Crew.png)

Use the arrows or colour swatches under **Your skin** before hosting,
joining or starting a job. Each player chooses their own outfit. The model,
sleeves and name colour update together. The choice is saved on your PC.
New players who have yet to choose a skin get distinct outfits when joining.
**M** also opens the lobby from the solo yard. Return to solo to wear
your chosen outfit there.

## Invite a friend

Share the [Windows release](https://github.com/nithinp1/Thenga-game/releases/tag/v0.6.1) with your friend. No Tailscale or game account is needed. The [friend guide](PLAY-WITH-A-FRIEND.txt) includes first steps
for a climber and catcher.

1. Both players press **M** at the opening yard, choose **Internet** and enter names.
2. The host clicks **Host online**, waits for the room and clicks **Copy code**.
   Send the code privately. Keep the game open for the whole session.
3. Your friend clicks **Paste** under **Join by code**, then **Join room**.
   They can also type the 16 characters. Hyphens are optional.
4. Once you see both names, the guest can choose **Ready up**. The host
   clicks **Start job**. Use **Lock room** to close unoccupied seats.

**If lookup fails**, use **Copy full code** and paste it in the same field.
The full code skips the temporary room record lookup. If the host sees
**Full code ready**, use that option immediately. Starting a new room makes
a new code. There is no host migration.

Internet hosting and joining use [Iroh's public test infrastructure](https://docs.iroh.computer/add-a-relay).
The game connects through a relay and can switch to a direct connection.
The relay is rate-limited and may be unavailable. Both types of Internet
code need reachable relays. Only share codes with trusted friends. Game
traffic uses encrypted QUIC. Relays see network metadata and players may
see each other's IP addresses when connected directly.

**On a trusted home network**, both players can choose **LAN**.
The host clicks **Host a private room**. The guest uses **Find on LAN**
and the four-digit PIN or pastes **Copy invite** in the host address field.
LAN uses direct, unencrypted IPv4 on UDP 28741 and optional discovery on
UDP 28742. LAN and offline solo work independently of Iroh.

### In the yard

| Action | Control |
| --- | --- |
| Walk and run | WASD and Shift |
| Mount the tree | Walk right up to the trunk and press E. Look up to climb when loose fruit is nearby. |
| Jump | Tap Space on the ground. You can run and jump or catch a high pass. |
| Catch | Hold the right mouse button with empty hands under a throw. |
| Throw to another player | Left click or hold and release. Right click drops the fruit. |
| Collect a missed shot | Look down to select a good coconut in reach. Gold brackets mark it. E picks it up. Right click puts it down. |
| Bank a coconut | E near the woven basket. F faces the basket when carrying. |
| Catch a slipping climber | Brace with Space on the same palm within arm's reach. |
| Revive a knocked-out player | Empty your hands and hold E beside their head for 1.65 seconds. |
| Call out | 1 ready, 2 heads up, 3 basket, 4 come down |
| Chat and voice | T for text. Enable proximity voice in Esc settings, then hold V. |
| Scores and settings | Hold Tab for crew stats. Esc opens the live menu and the meme sounds switch. |

Aim for a teammate's raised hands. A good catch earns ₹40 extra once
the fruit lands safely. Multiple passes share one bonus. A good coconut
already on the ground can still earn ₹30 in the basket. Meet the targets and return to the yard together. When loose fruit remains,
the team has nine seconds to start collecting it before the bill closes.

A direct head hit sends a player into a ragdoll fall. Stars mark the
downed player. The coconut splits on impact and supplies the water.
A friend can revive them even if the tree is empty. Releasing E cancels
the pour. Players can still talk while down. If both players go down in
a duo, or all players in a larger room, the job ends with zero pay.
The host presses **R** to retry the same yard or to move on after a win.

## Your first solo harvest

1. Walk with **WASD** and run with **Shift**. Get right up to the trunk,
   press **E** to mount and hold **W** to climb. When you see the hive,
   hold **D** for half a second
   to move around it. If you slip, press **Space** while the ring is visible.
   A missed grip sends you tumbling back down. Your cuts and income survive.
2. At the crown, aim at a green coconut. When white brackets appear around
   it, **left-click once**. The billhook cuts the stalk and your free hand
   catches the fruit. A yellow band on a brown frond means a bonus trim.
3. Let the view turn down, or use your mouse. **Left-click again** to toss.
   Hold the button and release for a harder throw. **Right-click** drops
   the fruit straight from your hand. Try to land it in the woven basket.
4. **F** looks up again. Circle with **A** or **D** to reach the next bunch.
   In Mango Court, send down three from the first palm. Hold **S** to climb
   down, then press **F** on foot to face the other palm. Send down three
   more from that tree and descend. If loose fruit remains, you get nine seconds to start
   collecting it. Carry it to the basket for the bonus. Press **Enter** with
   empty hands to collect your pay immediately after descending.

| Control | Action |
| --- | --- |
| WASD / Shift / Space in yard | Walk / run / jump |
| W / S on palm | Climb smoothly / descend in either mode |
| C | Switch between smooth and hand-over-hand climbing |
| E | Pick up a loose coconut, bank it at the basket, or mount the palm up close |
| Left, right, left… | In hand-over-hand mode, alternate mouse clicks to climb. Start on the left. |
| A / D | Circle the trunk or dodge a chappal |
| Space on palm | Hold to brace, press to catch a slip |
| Mouse / F | Look around / face the yard with a coconut or the palm without one |
| Left click at the crown | Cut and catch the selected coconut or trim at a yellow band |
| Left click with a coconut | Throw in the direction you are looking. Hold for more power. |
| Right click with a coconut | Drop it |
| Q with a coconut | Whistle to warn the customer |
| Esc | Pause, adjust controls and sound, restart or quit |
| F11 | Toggle fullscreen |
| R | Next yard on the bill, retry after game over or restart from solo pause |

Smooth climbing is the default. The game saves mode, sensitivity, camera
bob and sound in Godot's `user://preferences.cfg`. Click Sound in the
pause menu to switch between all audio, effects only and mute.
The mini-cam and throw dialogue are gone. Whistling still gets a reply.
A coconut to the head plays [faaah.mp3](game/audio/faaah.mp3) and knocks
the player out. A torso hit bruises the coconut and leaves the player up.
It shares the customer and property damage clip `vasu-sound-hit.mp3`.
Knockouts take priority on one reaction channel. Vasu contains strong language. Use **Meme sounds** to silence meme reactions or choose
**Effects only** to silence speech.

## The bill

Each fruit counts once on first impact or loss. The husk bounces higher
on hard earth, then the coconut rolls to a stop. Wait for gold brackets
to pick it up. Rebounds never add a second charge or payment.
A good coconut earns ₹50. Landing in the basket adds ₹30. Each of the three
dry fronds on a palm is worth another ₹20. Fruit lost over the wall or on a roof
earns nothing. Hitting the customer or a chicken bruises the fruit.

A broken mirror costs ₹120, a scooter dent ₹40 and a broken tile ₹50.
The message at impact shows the change in pay. For example, a good
coconut hitting a mirror brings in ₹50 and costs ₹120, a ₹70 loss.
The receipt lists the earnings and repairs separately.

Babu throws his chappal after the second direct hit. Sasi gives you one
more chance. Each further hit shortens the warning and speeds up the
chappal. Brace with **Space** or circle away when he throws. If it
connects, you get one chance to grab the trunk.

Each property has its own bill. Progress lasts for the current session.

## Change one thing yourself

Try changing `EARTH_RESTITUTION` in [flight.gd](game/scripts/flight.gd)
from `0.435` to `0.32`. Drop a coconut with right click. Less speed survives
the impact, so its first bounce will be lower. The grass setting is separate.

Open [ground_fruit.gd](game/scripts/ground_fruit.gd) and find
`const REACH := 1.90`. Try `2.10` to pick up a coconut from 20 cm farther
away. The gold brackets and the pickup action share this value. Climbing
uses its own `MOUNT_DISTANCE` of 1 metre from the centre of the trunk in
[worker.gd](game/crew/worker.gd).

For a co-op experiment, open [crew/knockout.gd](game/crew/knockout.gd)
and change `POUR_TIME` from `1.65` to `1.0`. This is how many seconds
a player needs to hold E. The water animation and progress bar use that
same value. Keep both players on the same version.

### Change the climbing speed

1. Double-click [Edit THENGA.cmd](Edit%20THENGA.cmd). On another PC, open
   [game/project.godot](game/project.godot) with the standard Godot 4.8 editor.
2. In the FileSystem panel open [scripts/climber.gd](game/scripts/climber.gd).
   Find `const UP_SPEED := 1.83`. That number means metres per second.
3. Try `2.4`, save and press **F5**. Walk to the tree, press **E** and
   hold **W**. You now have less time
   to react to the hive. Press **F8** to stop. Change the value back to
   `1.83` to restore the original pace.

The line `height = clampf(height+speed*dt,0.0,TOP)` adds the distance you
travelled since the last update. Multiplying by elapsed seconds keeps
movement consistent across different frame rates. The clamp keeps the player
between the ground and the top.

F5 runs the editable project. To update the standalone game, close the
running EXE and choose **Project → Export → Windows → Export Project**.
Install the matching Godot 4.8 Windows export templates first.

To experiment with throwing, try changing `CRUISE_SPEED` from `7.6` to
`9.0` in the same file. A quick toss will travel farther. A fully charged
throw still uses `FULL_SPEED`. The launch speed is interpolated between
these two values as you hold the mouse button.

## Where to look next

| File | What it controls |
| --- | --- |
| [main.tscn](game/main.tscn) | The scene tree and first-person camera |
| [job.gd](game/scripts/job.gd) | Keyboard and mouse input, pausing and job completion |
| [climber.gd](game/scripts/climber.gd) | Reach, grip, height, movement and blade contact |
| [route.gd](game/scripts/route.gd) | Level names, palm positions, hazards and targets |
| [landmarks.gd](game/art/landmarks.gd) | River boats, rope wheels, monsoon rain and festival lights |
| [palm_visitors.gd](game/art/palm_visitors.gd) | Squirrel model, running animation and wind ribbons |
| [palm.gd](game/scripts/palm.gd) | Tree geometry, wind, hive and individual falling fronds |
| [body.gd](game/scripts/body.gd) and [fall.gd](game/scripts/fall.gd) | Hand and foot placement, blade animation and ragdoll motion |
| [coconut.gd](game/art/coconut.gd) | The shape, colour and stem of each fruit |
| [flight.gd](game/scripts/flight.gd) | Gravity, collisions, bounces and landings |
| [harvest.gd](game/scripts/harvest.gd) | Pay, damage, customer reactions and chappal flight |
| [uncle.gd](game/scripts/uncle.gd) | The customer's walk, temperament and animations |
| [yard.gd](game/scripts/yard.gd) | The courtyard, lighting, animals and prop locations |
| [hud.gd](game/ui/hud.gd) | Ground and climbing prompts, menus and receipt |
| [ground_fruit.gd](game/scripts/ground_fruit.gd) | Selecting, picking up and banking settled fruit |
| [crew_skins.gd](game/art/crew_skins.gd) and [lineup.gd](game/crew/lineup.gd) | Wardrobe palette and live lobby models |
| [mesh_builder.gd](game/art/mesh_builder.gd) | Smooth curved surfaces, sharp edges and batched geometry |
| [room.gd](game/crew/room.gd) and [discovery.gd](game/crew/discovery.gd) | Room life cycle, lobby, LAN discovery and game messages |
| [code.rs](native/crew_link/src/code.rs) and [transport.rs](native/crew_link/src/transport.rs) | Online invites, encrypted connections and frame delivery |
| [worker.gd](game/crew/worker.gd) and [shift.gd](game/crew/shift.gd) | Walking, catches, revives and shared outcomes |
| [knockout.gd](game/crew/knockout.gd) and [revive.gd](game/art/revive.gd) | Ragdoll, cracked coconut, stars and water |
| [state.gd](game/crew/state.gd) and [voice.gd](game/crew/voice.gd) | Networked movement, world state and voice |
| [panel.gd](game/crew/panel.gd) and [crew_hud.gd](game/crew/crew_hud.gd) | Lobby, live menu and shared receipt |
| [Asset credits](credits/ASSETS.md) | Models, animation, speech, fonts and engine licences |

## Development notes

Import [game/project.godot](game/project.godot) in Godot 4.8 and press F5.
With Windows export templates installed, run `pwsh -File .\tools\package-windows.ps1`
to export the Windows executable and portable ZIP. Pass `-Godot` with the
console executable's path if needed. Pass `-MakeNSIS` with the path to
`makensis.exe` to build the per-user installer with NSIS 3.

The source archive includes the Windows x64 DLL under `game/crew/native/`.
Changing gameplay in GDScript only needs Godot. If editing the Rust transport,
use Rust for Windows x64 MSVC with the C++ build tools and Windows SDK.
Close the project before rebuilding. Run `pwsh -File .\tools\build-online.ps1`
from the project root, then export Windows from Godot. Cargo versions are
pinned in `native/crew_link/Cargo.lock`. With dependencies cached, regenerate
notices using `python tools/online_credits.py` and include the credits folder
alongside the executable, the extension and both player guides.

### Room transitions

The `CrewRoom` autoload holds the connection, roster, voice preferences,
chat history and room lock while Godot loads each new property. The host
starts a new round number, waits for the crew's ready messages, then
releases the crew into the yard. The round number filters out stale
movement and impact messages. Slow-loading clients can still catch up
from a complete world snapshot. Both transports use protocol THENGA-6-1.

Run `pwsh -File .\tools\test.ps1 -PalmOrders` to check Mango Court solo
and in a two-player room. The solo check clears each palm first in turn.
The crew check sends down nine from A and five from B, verifies the bill
stays closed, then delivers the sixth from B to finish the level.

Run `pwsh -File .\tools\test-crew.ps1 -Route -Players 2` for a local
transition check. Use `-Players 4` for a full crew or add `-Internet` to
use a temporary online room between processes on one PC. The check uses
shortened rounds to exercise all five levels, a retry, the loop back to
the first yard and simultaneous changes on separate palms. It checks
that the connection, seat, skin and lock stay the same. Two separate
home connections have yet to be verified.

The full suite in `tools/test.ps1` uses some controls and expectations from the
single-palm prototype. Those drivers need updating for current controls,
knockouts and the multi-palm targets.

### Regenerating assets

The included audio is ready to use. [make_sounds.py](tools/make_sounds.py)
can regenerate the yard and impact effects using NumPy and SciPy.
[make_memes.py](tools/make_memes.py) uses the same tools for the original
FAAAH, bass drop, metal pipe, wow, water and sad violin reactions.
[make_reactions.py](tools/make_reactions.py) generates the synthesized replies.
[make_damage.py](tools/make_damage.py) is retained for the archived synthetic
callout. The current hit sound is [vasu-sound-hit.mp3](game/audio/vasu-sound-hit.mp3). To regenerate the character sheet, run Godot with
`--path game --audio-driver Dummy --script ../tools/render_crew.gd` from the
project root. This renders the outfits and illustrated field guide. For the
route card and installer icon, use `--path game --resolution 1440x810 --audio-driver Dummy --script ../tools/render_route.gd -- --playtest`.

[Credits and asset licences](credits/ASSETS.md) include the sources for
the fonts, third-party models, voice assets and multiplayer dependencies.
