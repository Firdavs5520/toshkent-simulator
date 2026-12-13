---
name: ts-ingame-radio
description: Design in-car radio stations for Toshkent Simulator - station formats (pop, estrada, classic maqom, news, talk), host links and jingles, ads for fictional brands, weather and traffic news that react to the game, licensing rules for music, AI-generated or commissioned tracks, streaming playback, ducking under dialogue. Use when building or extending scripts/radio.gd.
---

# In-game radio

Project facts: `scripts/radio.gd` exists; engine sound `scripts/engine_audio.gd`; audio skills
already in the repo (godot-audio, scenario-godot-audio, elevenlabs-music, om-ai-music-audio).

## Stations (original names, no real stations)
| Station | Format | Content |
|---|---|---|
| "Toshkent FM" | modern Uzbek pop | 8-12 original tracks, energetic host |
| "Estrada 90" | retro estrada and disco | nostalgic host, dedications |
| "Maqom" | classical / folk instrumentals | calm, few words |
| "Yo'l Radiosi" | talk + news | traffic, weather, funny call-ins, mission hints |
Each station: playlist, host links (intro/outro lines), jingles (3-5 s), fake ads (fictional
products, light humour), news blocks every ~6 game hours.

## Reactive content (cheap, big payoff)
Lines tagged by game state: weather (`rain`), time (`morning`), the player's wanted level ("Chilonzorda
politsiya oq mashinani quvmoqda..."), finished missions, traffic jams near the player. Pick from
tagged pools; never repeat a line within 30 minutes.

## Music licensing (strict)
No real songs or real artists without written licences. Options: commissioned tracks with a
written licence; CC0/CC BY music (credit it); AI music services whose terms grant commercial use on
your plan (keep the terms page and the generation date); own compositions.

## Playback
- Each station is a virtual timeline: when you switch, start at `(game_time % playlist_length)` so it
  feels like it was playing all along.
- Stream `.ogg` (`AudioStreamOggVorbis`, loop off), pre-load the next track in a thread.
- Bus routing: Radio bus -> car interior EQ (low-pass when outside the car, full inside) ->
  Master. Duck the radio by -10 dB when dialogue plays (sidechain compressor on the Radio bus fed
  by the Dialogue bus, or a simple volume tween).
- Radio off when the engine is off; volume and station keys on keyboard and pad.

## Sources
- Godot docs: AudioStreamOggVorbis, audio buses, AudioEffectCompressor (sidechain)
- Radio design patterns from open-world games (station formats, reactive news), no content copied
