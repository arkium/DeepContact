# Deep Contact

**Simulation tactique de sous-marin nucléaire d'attaque, en 2D rétro, réalisée avec Godot 4.7.2.**

Vous commandez un SNA américain de classe 688 ou un SNA soviétique Alfa. Vous écoutez au sonar, calculez une solution de tir, vous glissez sous la thermocline, hissez le périscope au bon moment et lancez vos torpilles filoguidées avant que l'escorte ne vous repère.

![Écran titre de Deep Contact](docs/screenshots/01_titre.png)

> [!NOTE]
> **Inspiré de *688 Attack Sub*, écrit en salle blanche.**
> Deep Contact rend hommage à *688 Attack Sub*, la simulation de sous-marin publiée par Electronic Arts en 1989. Ce n'est pas un portage : le jeu a été écrit de zéro avec Godot, en salle blanche, sans rien reprendre de l'original. Voir [Inspiration et salle blanche](#inspiration-et-salle-blanche).
>
> Projet indépendant, **sans aucune affiliation** avec Electronic Arts ni avec le projet [688-Attack-Sub-Enhanced](https://github.com/Indr1d-C0ld/688-Attack-Sub-Enhanced). Voir [Avertissement](#avertissement--aucune-affiliation).
>
> Développé en **vibe coding** avec **Gemini** et **Claude**. Voir [Développement assisté par IA](#développement-assisté-par-ia-vibe-coding).

---

## Aperçu

| Poste central | Sonar |
| --- | --- |
| ![Poste central : compas, vitesse, immersion et liste des contacts](docs/screenshots/03_poste_central.png) | ![Sonar : cascade passive large bande avec trois cargos détectés](docs/screenshots/04_sonar.png) |
| **Carte tactique** | **Périscope** |
| ![Carte tactique : convoi détecté et torpille Mk48 filoguidée en route](docs/screenshots/05_carte_tactique.png) | ![Périscope : cargo en vue à 2,7 milles nautiques](docs/screenshots/08_periscope.png) |
| **Conduite de tir** | **Radio et journal de bord** |
| ![Conduite de tir : quatre tubes chargés, Mk48 et Harpoon](docs/screenshots/06_armes.png) | ![Radio : ordres de mission, situation et journal](docs/screenshots/07_radio.png) |

![Briefing de la mission « Attaque de convoi »](docs/screenshots/02_briefing.png)

## Fonctionnalités

- **Deux bâtiments jouables** : le SNA 688 (33 nœuds, 1 300 pieds) et le K-123 Alfa soviétique (42 nœuds, 2 000 pieds).
- **Six missions et une campagne dynamique** : exercice de tir, attaque de convoi, chasseur-tueur, embuscade dans un détroit, chasse au Typhoon, percée de l'Alfa. La campagne enchaîne les missions et garde l'état du bâtiment : avaries, dotation en armes et grade.
- **Six postes** : central, sonar, carte tactique, armes, périscope, radio. Ils se pilotent au clavier ou à la souris (compas, jauges, profil d'immersion, carte).
- **Acoustique** : bruit propre et cavitation, thermocline, angle mort arrière, classification et analyse du mouvement de la cible, ping actif et contre-détection.
- **Armes** : torpilles Mk48 filoguidées, missiles antinavires Harpoon, leurres acoustiques.
- **Adversaires** : cargos, frégates d'escorte, navires neutres à identifier avant de tirer, hélicoptères anti-sous-marins (sonar trempé, bouées acoustiques) et sous-marins Alfa, Kilo, Akula et Typhoon.
- **Environnement** : relief du fond et côtes, jour et nuit, brume, état de la mer. Mâts ESM et radar, stadimètre au périscope.
- **Présentation** : interface en français et en anglais, lecture vocale des ordres et des messages radio, filtre CRT rétro facultatif, 28 sons générés par le code.

## Lancer le jeu

Le moteur n'est pas inclus dans le dépôt.

1. Téléchargez **Godot 4.7.2**, version standard (pas la version .NET), depuis la [page des versions de Godot](https://godotengine.org/download/archive/).
2. Récupérez le projet : bouton **Code** de cette page GitHub, puis **Clone** ou **Download ZIP**.
3. Ouvrez `project.godot` dans Godot et lancez le jeu avec `F5`. Vous pouvez aussi, en ligne de commande, depuis le dossier du projet :

   ```powershell
   .\Godot_v4.7.2-stable_win64.exe --path .
   ```

## Commandes

| Touche | Action |
| --- | --- |
| `F1` – `F6`, `Tab` | Changer de poste : Central, Sonar, Carte, Armes, Périscope, Radio |
| `←` / `→` | Cap (±5°, ou rotation continue si on maintient), ou clic sur le compas |
| `↑` / `↓`, `0`, `9` | Vitesse (±1 nœud), stop, vitesse maximale, ou clic sur la jauge |
| `PgPréc` / `PgSuiv`, `W` / `S` | Immersion (±50 pieds), ou clic sur la jauge ou le profil d'immersion |
| `+` / `-` | Compression du temps, de ×1 à ×32 |
| `T` / `Maj+T` | Cible suivante / précédente, ou clic sur un contact |
| `Espace` | Ping sonar actif |
| `1` – `4`, `M` / `N`, `L` | Choisir un tube, choisir Mk48 ou Harpoon, charger |
| `F` / `Entrée`, `D` | Tirer, lancer un leurre |
| `P`, `Q` / `E`, `Z` | Hisser ou rentrer le périscope, le tourner (ou le faire glisser), zoomer |
| `X`, `R`, `G` | Mât ESM, radar de surface, stadimètre |
| `V` | Écouter le briefing ou relire les ordres |
| Molette | Zoom de la carte tactique |
| `F7`, `F8`, `F9`, `F10` | Voix, son, filtre CRT, langue FR / EN |
| `H`, `Échap` | Aide, pause (`Q` en pause : abandonner la mission) |

## Tests automatisés

Les tests tournent sans fenêtre (mode headless) :

```powershell
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_simulation.gd
.\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui_smoke.gd
```

## Outils

- **Sons** : `tools/generate_audio.gd` génère les 28 fichiers de `assets/audio/` (44,1 kHz, 16 bits).

  ```powershell
  .\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/generate_audio.gd
  ```

- **Captures d'écran** : `tools/capture_screenshots.gd` refait les images de ce README dans `docs/screenshots/`. Il a besoin d'une fenêtre : lancez-le sans `--headless`.

  ```powershell
  .\Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/capture_screenshots.gd
  ```

## Structure du projet

| Dossier | Contenu |
| --- | --- |
| `scripts/core/` | Simulation pure, indépendante de l'interface : `SimWorld`, `Vessel`, `Weapon`, `Contact`, `Bathymetry`, `MissionDB`, `CampaignState` |
| `scripts/ui/` | Écrans (titre, briefing, débriefing), interface de jeu, thème rétro et les six postes (`stations/`) |
| `scripts/autoload/` | `Lang` (langue et réglages), `AudioManager` (sons et synthèse vocale) |
| `data/missions.json` | Missions : textes FR/EN, unités, points de passage, objectifs, relief |
| `assets/` | Illustration du titre, sons, shader CRT |
| `tests/`, `tools/` | Tests headless, générateurs de sons et de captures |
| `docs/screenshots/` | Images du README |

## Inspiration et salle blanche

Deep Contact s'inspire de *688 Attack Sub* (Electronic Arts, 1989) : l'idée de commander un sous-marin d'attaque depuis plusieurs postes, de traquer des convois et de jouer au chat et à la souris avec un Alfa soviétique.

Le projet est parti d'une page blanche : le jeu a été écrit de zéro, **en salle blanche** :

- aucun élément du jeu original n'a été utilisé, décompilé ni copié : ni code, ni données, ni graphismes, ni sons, ni textes ;
- les règles de simulation viennent de la description du genre et de données publiques réelles : sous-marins de classe 688 (Los Angeles) et Alfa, torpille Mk48, missile Harpoon. Toutes les valeurs sont des estimations, listées dans [MECHANICS.md](MECHANICS.md) ;
- les graphismes sont dessinés par le code, les sons sont générés par le code, et l'illustration du titre est une création originale (voir [CREDITS.md](CREDITS.md)) ;
- « 688 » désigne la classe réelle de sous-marins de l'US Navy (USS *Los Angeles*, SSN-688), pas le jeu.

## Avertissement : aucune affiliation

Deep Contact est un projet de fan **indépendant et non officiel**. Il n'est ni affilié, ni approuvé, ni soutenu par :

- **Electronic Arts**, ni par aucun autre éditeur ou détenteur de droits de *688 Attack Sub* ;
- le projet **[688-Attack-Sub-Enhanced](https://github.com/Indr1d-C0ld/688-Attack-Sub-Enhanced)** (Indr1d-C0ld), dont aucun code ni contenu n'a été repris.

*688 Attack Sub* et Electronic Arts sont des marques de leurs propriétaires respectifs. Tous les noms cités ne servent qu'à indiquer la source d'inspiration.

## Développement assisté par IA (vibe coding)

Deep Contact est un projet de **vibe coding**. Le code, les données des missions et la documentation ont été produits en dialoguant avec des assistants d'intelligence artificielle, **Gemini** (Google) et **Claude** (Anthropic), sous la direction de l'auteur, qui a fixé les objectifs, joué et décidé de ce qui était gardé. L'illustration de l'écran titre a été générée avec Nano Banana Pro, via fal.ai.

## Documentation

- [Mécaniques de simulation](MECHANICS.md) : toutes les valeurs utilisées par la simulation
- [Feuille de route](ROADMAP.md) : ce qui est livré et ce qui est prévu
- [Crédits](CREDITS.md)

## Licence

Copyright © 2026 les contributeurs de Deep Contact.

Deep Contact est un logiciel libre, distribué sous la **licence publique générale GNU, version 3 ou ultérieure** (GPL-3.0-or-later). Vous pouvez le redistribuer et le modifier selon ses termes. Il est fourni **sans aucune garantie**. Le texte complet est dans le fichier [LICENSE](LICENSE).

Le moteur Godot est distribué séparément sous sa propre licence (MIT).

---

## English summary

**Deep Contact** is a retro 2D tactical nuclear attack submarine simulation built with Godot 4.7.2. You command a US 688-class or a Soviet Alfa-class SSN across six missions and a dynamic campaign, from six stations: Conn, Sonar, Nav, Weapons, Periscope and Radio. The game is available in English and French: press `F10` in game.

- **Inspired by *688 Attack Sub*** (Electronic Arts, 1989), as a tribute. It is **not a port**: it is a **clean-room** reimplementation. No code, data, graphics, sounds or text from the original game were used, disassembled or copied. The simulation values are estimates based on public real-world data (see [MECHANICS.md](MECHANICS.md)).
- **No affiliation**: this is an independent, unofficial fan project, not affiliated with, endorsed or sponsored by Electronic Arts or any other rights holder of *688 Attack Sub*, nor by the [688-Attack-Sub-Enhanced](https://github.com/Indr1d-C0ld/688-Attack-Sub-Enhanced) project. All trademarks belong to their respective owners.
- **AI-assisted**: the game was "vibe coded" with **Gemini** (Google) and **Claude** (Anthropic), directed by the author.
- **License**: GPL-3.0-or-later (see [LICENSE](LICENSE)).
