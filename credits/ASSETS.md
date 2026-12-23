# THENGA credits

## Models and animation

The **Bee** and **Chicken** models, rigs, textures, and animation clips are by
[Quaternius](https://quaternius.com/packs/cutemonsters.html), from the Cute Animated Monsters Pack.
Both are [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
The GLBs came from [CodePawl's engine-ready conversion](https://huggingface.co/datasets/codepawl/quaternius-glb).

| File | Clip used | Download |
| --- | --- | --- |
| Bee.glb | Flying | [Bee](https://huggingface.co/datasets/codepawl/quaternius-glb/resolve/main/engine/cutemonsters__Bee/cutemonsters__Bee.glb) |
| Chicken.glb | Walk | [Chicken](https://huggingface.co/datasets/codepawl/quaternius-glb/resolve/main/engine/cutemonsters__Chicken/cutemonsters__Chicken.glb) |

The coconuts, customer, palm, fronds, climber, billhook, yard and props were created specifically
for this prototype using procedural geometry. The climbing, cutting and
falling motion is calculated in the game. The ambient loop and most
sound effects were synthesized for THENGA.

The eight co-op outfits, heads, cracked coconut, water and stars are
original procedural artwork. The game simulates knockouts using its own
ragdoll solver. The archived FAAAH, wow, bass boom, metal pipe, violin and pouring
effects were synthesized locally from oscillators, filtered noise and
vocal resonances using `tools/make_memes.py`.

## Five-yard route

The palm squirrel, wind ribbons, mangoes, coir wheels, fishing net, canoes,
ferry landing, monsoon rain and festival decorations are original models or
effects generated for THENGA. The original rebound, squirrel, wind and rain
audio comes from `tools/make_sounds.py`. The route card and Windows icon are
rendered from the game assets by `tools/render_route.gd`.

## Hit and knockout sounds

The creator supplied `game/audio/vasu-sound-hit.mp3` for customer hits,
property damage and teammate body hits, and `game/audio/faaah.mp3` for
knockouts. Both MP3s are unchanged. Original authors and redistribution
licences were not specified. The speech licence below
applies only to the synthesized recordings.

## Synthesized Malayalam speech

The Windows build uses two short replies to an intentional whistle.
The earlier throw dialogue and synthesized damage callout remain in
the source archive and are excluded from the Windows release.

The recordings were generated locally with [Piper](https://github.com/OHF-Voice/piper1-gpl)
and the [ml_IN Google medium voice](https://huggingface.co/rhasspy/piper-voices/tree/main/ml/ml_IN/google/medium).
The game ships with the output clips and needs no speech engine or
network connection to play them.

The [model card](https://huggingface.co/rhasspy/piper-voices/blob/main/ml/ml_IN/google/medium/MODEL_CARD)
identifies the Malayalam training corpus as [OpenSLR 63](https://www.openslr.org/63/),
© 2018, 2019 Google, Inc. See Fei He and colleagues,
[Open-source Multi-speaker Speech Corpora for Building Gujarati, Kannada, Malayalam, Marathi, Tamil and Telugu Speech Synthesis Systems](https://aclanthology.org/2020.lrec-1.800/).
The card also credits the Hi-Fi TTS reader 92 base voice by Cori Samuel.

The generated Malayalam reaction clips and corresponding mouth timing
in `game/audio/voices/`, together with `game/audio/damage.wav`, are provided under
[Creative Commons Attribution-ShareAlike 4.0 International](https://creativecommons.org/licenses/by-sa/4.0/).
See `OpenSLR63-LICENSE.txt`. The source script `tools/make_reactions.py`
uses speaker settings 27 and 37, adjusts pace, filters bass, trims and
pads the recordings, compresses the levels and extracts mouth positions.
The archived synthetic damage effect uses speaker 31. `tools/make_damage.py` adjusts the
pace and pitch, compresses the voice and adds a short courtyard echo.
Keep this attribution with the audio and mark changes when adapting it.

## Fonts

[Barlow SemiBold](https://github.com/google/fonts/tree/main/ofl/barlow)
and [Barlow Condensed ExtraBold](https://github.com/google/fonts/tree/main/ofl/barlowcondensed)
by the Barlow Project Authors are included under the SIL Open Font License 1.1.
[Noto Sans Malayalam](https://fonts.google.com/noto/specimen/Noto+Sans+Malayalam)
by the Noto Project Authors is included under the same licence for
Malayalam captions and the rupee symbol. The three OFL text files are in
this folder. The font came from the
[Google Fonts source](https://github.com/google/fonts/tree/main/ofl/notosansmalayalam).

## Optional Internet rooms

The Windows download includes `thenga_link.dll`, built from the game's
`native/crew_link/` sources. It uses [Iroh 1.7.0](https://github.com/n0-computer/iroh/tree/v1.7.0)
under Apache 2.0 or MIT and [godot-rust 0.5.6](https://github.com/godot-rust/gdext)
under MPL 2.0. The full crate index, source downloads and notices are in
`Online-notices.txt`. See also `Iroh-Apache-2.0.txt` and `gdext-MPL-2.0.txt`.
The bindings and dependency sources are unmodified.
Only Internet hosting or joining starts this transport. It uses Iroh's
[public testing relays](https://docs.iroh.computer/add-a-relay).

## Engine

Built with [Godot Engine](https://godotengine.org/), version 4.8 stable.
The engine licence and the engine's third-party notices are in
`Godot-LICENSE.txt` and `Godot-COPYRIGHT.txt`. Keep this folder with the game when sharing a build.
