---
name: ts-voice-direction
description: Direct Uzbek and Russian voice lines for the game with AI TTS or real actors - casting by character, script formatting for TTS, emotion and pacing tags, pronunciation fixes for Uzbek words, recording specs, loudness, naming, and a review pass. Use when making voice-overs, radio hosts, NPC barks or phone calls that sound robotic or wrong.
---

# Voice direction (Uzbek + Russian)

Related skills: `elevenlabs-text-to-speech`, `ai-voice-lines`, `om-voiceover`, `voiceover-lufs-mastering`,
`audio-soundcheck`. This skill is about **direction**: what to ask for and how to check it.

## Cast sheet (one row per character)
Name, age, region (Tashkent unless stated), voice (low/mid/high, warm/rough), energy, speech speed,
register (Siz/sen), sample line. Keep the same voice ID for a character forever.

## Writing for TTS
- Uzbek TTS quality varies: test each voice on a pronunciation sheet first:
  `o'zbek, g'alaba, qishloq, shaharcha, ng (tong), x vs h (xona, hovli), q (qaror)`.
- If a voice says `q` like `k` or drops `g'`, try respelling hints (`g'` -> `gh` in the prompt only),
  or choose another voice. Never ship wrong pronunciation of place names: Chilonzor, Yunusobod,
  Chorsu, Bodomzor, Mirzo Ulug'bek.
- One line per file. Punctuation controls pacing: comma = short pause, "..." = hesitation, "!" =
  energy. Avoid ALL CAPS.
- Emotion tags in the script (`[calm]`, `[angry]`, `[laughing]`, `[whisper]`) map to TTS settings
  (stability lower for emotional lines, higher for narration).
- Russian lines: native Russian voice, not the Uzbek voice speaking Russian, unless the character is
  meant to have an accent.

## Real actors (later)
Brief: character sheet + 3 reference lines + context of each line (who they talk to, what just
happened). Record 3 takes, 48 kHz 24-bit WAV, -18..-12 dBFS peaks, no music, quiet room.

## Delivery specs
- Mono WAV/OGG, 48 kHz; loudness: dialogue -23..-18 LUFS integrated per file, consistent
  across characters; peaks < -1 dBTP.
- Trim silence to 50 ms head, 150 ms tail.
- Name: `vo_<character>_<mission|bark>_<id>_<lang>.ogg`, e.g. `vo_rustam_m03_012_uz.ogg`.
- Subtitles always on by default; voice volume slider separate from music/SFX.

## Review pass
Listen at game volume with music: intelligible? natural stress? right emotion? matches the face/body
animation length? Log fixes in a table and re-generate only those lines.

## Sources
- EBU R128 / ITU-R BS.1770 loudness standards
- Game VO practice (see `om-voiceover`, `gds-dialogue-systems`)
