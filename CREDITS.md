# Crédits

## Moteur

- **Godot Engine 4.7.2** (licence MIT), avec des scripts en GDScript 2.0 à typage strict.

## Graphismes

- `assets/textures/title.png` : illustration originale d'un sous-marin en pixel art rétro, pour l'écran titre. Elle a été générée avec Nano Banana Pro (Google), via fal.ai.
- Tout le reste est dessiné par le code en 2D (`CanvasItem._draw`). Un shader CRT facultatif s'y ajoute (`assets/shaders/crt_retro.gdshader`, `F9` pour l'activer).

## Sons

- `assets/audio/*.wav` : 28 effets et ambiances, synthétisés par `tools/generate_audio.gd` (44,1 kHz, PCM 16 bits) : pings sonar, lancements, explosions, alarmes, klaxon de plongée, chasses aux ballasts, craquements de coque, bruit d'écoulement, radio, etc. Aucun son n'a été enregistré ni importé.
- Voix : la lecture des ordres et des messages radio utilise la synthèse vocale du système d'exploitation (API de synthèse vocale de Godot).

## Police

- Police de secours intégrée à Godot (`ThemeDB.fallback_font`).

## Développement

- Projet réalisé en **vibe coding** avec **Gemini** (Google) et **Claude** (Anthropic), sous la direction de l'auteur.

## Inspiration

- *688 Attack Sub* (Electronic Arts, 1989) : source d'inspiration seulement. Deep Contact a été écrit en salle blanche : aucun code, aucune donnée, aucun graphisme, aucun son ni aucun texte du jeu original n'a été utilisé.
- Deep Contact n'a **aucune affiliation** avec Electronic Arts, avec un autre détenteur de droits de *688 Attack Sub*, ni avec le projet [688-Attack-Sub-Enhanced](https://github.com/Indr1d-C0ld/688-Attack-Sub-Enhanced).
