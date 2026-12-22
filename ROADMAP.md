# Feuille de route — Deep Contact (Godot 4.7)

## Phase 1 — Socle 2D rétro jouable (v0.1 — livré)

- Simulation complète écrite de zéro, en salle blanche (`SimWorld`) : acoustique avec thermocline et angle mort, IA convoi/frégate/Alfa, torpilles filoguidées, Harpoon, leurres (voir la section « Inspiration et salle blanche » du README).
- Missions externalisées dans `data/missions.json` (FR/EN).
- 6 postes tactiques interactifs en 2D rétro avec fenêtre redimensionnable (`canvas_items`), filtre CRT optionnel (`F9`), muet audio (`F8`), langue FR/EN sauvegardée (`F10`), contrôles directs à la souris (compas, jauges, profil d'immersion) et curseur de relèvement/distance sur la carte tactique.
- 28 effets et ambiances sonores synthétisés en `.wav` + suite de tests headless (`test_simulation.gd`, `test_ui_smoke.gd`).

## Phase 2 — Réalisme sous-marin & conduite de tir avancée

- **Sonar bande étroite (DEMON / LOFAR)** : analyse spectrale des raies acoustiques (pales, réacteur, auxiliaires) pour identifier manuellement la classe et la vitesse des contacts au lieu d'un simple minuteur de 30 s.
- **TMA manuelle (Target Motion Analysis)** : calcul de solution de tir par changement de cap (*zig-zag TMA*) avec indicateur d'incertitude (ellipse d'erreur sur la carte).
- **Sonar remorqué (*Towed Array*)** : déploiement à faible vitesse pour supprimer l'angle mort arrière (±30°), avec risque de rupture si la vitesse dépasse un seuil.
- **Filoguidage manuel & points de passage** : tracer un trajet *dog-leg* pour la Mk48 sur la carte, régler son immersion de recherche et sa distance d'activation de l'autodirecteur.
- **Avaries par sous-systèmes & discrétion** : pannes localisées (propulsion, sonar, tubes, barre, voie d'eau) avec priorisation des équipes de sécurité, plus un mode *Silence absolu* (*Rig for Ultra-Quiet*).

## Phase 3 — Environnement, unités & campagnes (livré)

- **Bathymétrie & géographie** : cartes de profondeur réelles (détroits, hauts-fonds, îles/côtes, talonnage, bruit de fond sous-marin, masquage de ligne de vue et échos relief au sonar actif) dans `Bathymetry` et `data/missions.json`.
- **Mâts supplémentaires & capteurs** : mât **ESM** (`X`, détection des émissions radar ennemies) et **radar de surface** (`R`, télémétrie balayée avec contre-détection) utilisables à l'immersion périscopique.
- **Périscope enrichi** : cycle jour/nuit, brume/état de la mer (impact sur la détection visuelle et le bruit ambiant), feux de navigation nocturnes, télémètre stadimétrique manuel (`G`) et secousses d'explosion.
- **Nouvelles unités & menaces** : navires **Neutres** à identifier avant tir (pénalité si coulés), **hélicoptères ASM** avec sonar trempant et bouées acoustiques (*sonobuoys*), sous-marins **Kilo**, **Akula** et **Typhoon** (double coque).
- **Campagne dynamique & faction soviétique** : enchaînement de missions persistant (`CampaignState` dans `user://campaign.json` avec réparations, dotation et grade) et commandement d'un sous-marin **K-123 Alfa** (42 nd, 2000 pi).

## Phase 4 — Confort, audio & polish

- **Sauvegarde / chargement** d'une mission en cours (`user://saves/`) et **relecture tactique** post-mission (tracé complet des trajectoires réelles en fin de partie).
- **Traitement audio Godot** : bus audio dédiés (sonar, coque, alarme) avec filtre passe-bas dynamique en plongée profonde et atténuation en compression temporelle.
- **Options joueur** : choix des unités (pieds/mètres, nœuds/km/h), volumes séparés, raccourcis personnalisables et export multiplateforme.
