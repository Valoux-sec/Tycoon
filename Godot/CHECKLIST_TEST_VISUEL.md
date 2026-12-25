# Checklist de test visuel — refonte 3D, graphique, map et game feel

Checklist manuelle rapide pour Godot 4.8 (Forward+, éditeur ou jeu lancé depuis `Godot/project.godot`).
Cocher chaque ligne après observation réelle ; noter toute anomalie avec la salle et l'angle de caméra.

## 0. Préparation et contrôles automatiques

- [ ] Lancer le scan éditeur headless (`--headless --path Godot --editor --quit`) : aucune erreur de parsing, aucune référence `res://` cassée.
- [ ] Exécuter `res://tests/smoke_test.gd`, `res://tests/grid_placement_test.gd` et `res://tests/activity_test.gd` avec le profil de test. Vérifier l’absence d’erreur et de fichier temporaire, ainsi que l’intégrité de la sauvegarde du joueur.
- [ ] Vérifier que `Godot/CHECKLIST_TEST_VISUEL.md` reste hors export (`exclude_filter` ou absence de `export_files`).
- [ ] Ouvrir le projet dans l'éditeur : la scène principale se charge sans erreur ni avertissement critique dans la console.

## 1. Vue globale et extérieur (jour, caméra par défaut)

- [ ] Le socle du diorama forme une dalle continue, sans jour, sans bord flottant ni élément coupé.
- [ ] La pelouse, le parvis, l'esplanade, l'allée, la placette à fontaine et la terrasse bois se raccordent proprement (pas de z-fighting ni de dalle qui dépasse).
- [ ] La végétation est regroupée en lots `NatureMultiMesh_*` : arbres, buissons et fleurs sont visibles aux emplacements prévus, à l'échelle et posés au sol (pas de tronc flottant ni de feuillage enterré).
- [ ] Aucun arbre, banc de place ou pot de porte ne provient d'`apk_game` : les essences et bacs à fleurs sont ceux de Kenney (palette verte sobre) ou le repli procédural.
- [ ] Les ombres portées sont nettes sur les arbres, buissons, lampadaires, bancs, parasols et la fontaine ; les surfaces plates (socle, pelouse, parvis, marquages, tapis, bordures, bacs) ne projettent pas d'ombre parasite et ne montrent ni acné ni décalage (peter-panning).
- [ ] Les deux réverbères s'allument au crépuscule et la nuit sans éclairer brutalement la pelouse.

## 2. Boutique et atelier principal

- [ ] Le seuil lumineux de `map_shop` et de son repli procédural est aligné sur le parvis. En vue initiale, la façade basse laisse voir les deux côtés du comptoir.
- [ ] L'enseigne reste lisible en isométrique et ne masque pas le comptoir ; les étoiles de niveau et les ailes dorées n'apparaissent qu'aux paliers prévus.
- [ ] Vérifier les deux sièges du canapé et les dix chaises du salon à pleine capacité. Les clients s’assoient sans traverser le mobilier. La file de six personnes reste sur le parvis, du côté opposé au salon.
- [ ] Vérifier les allers-retours entre chaque place et le comptoir, y compris au moment d’une construction. Le magasinier, les visiteurs et les piétons circulent dans les espaces ouverts.
- [ ] Observer le camion arriver par la route, tourner, déposer son colis et repartir par la voie opposée. Le solde est crédité à la fin du déchargement. Le quai accepte trois améliorations et le minuteur survit à la reprise.
- [ ] Dans l’Accueil, la plante laisse le deuxième établi libre et les clients accèdent au comptoir.
- [ ] Les trois paliers d'établi sont visuellement distincts (Basique sans extra, Pro avec tiroir/bacs/étagère, Expert avec loupe, extraction de fumée, oscilloscope).
- [ ] Les tapis et marquages au sol ne scintillent pas et ne projettent pas d'ombre.

## 3. Les 10 salles (verrouillées puis déverrouillées)

Pour chaque salle : vérifier l'état verrouillé (panneau bleu nuit, aucun meuble de jeu visible), puis déverrouiller et vérifier l'identité, les modules achetés et les collisions visuelles.

- [ ] Construire `main_workshop` après avoir vérifié son aperçu. Les trois premiers établis y sont transférés depuis l’Accueil.
- [ ] `showroom` : sol valorisant, présentoirs sur socles, éclairage d'accent discret, grande visibilité.
- [ ] `office` : bureaux ordonnés, rangements, plante, lumière neutre-chaude.
- [ ] `laboratory` : sol technique clair, mobilier de recherche lisible, lumière plus fraîche.
- [ ] `premium_lab` : finitions plus soignées que `laboratory`, contraste maîtrisé, accent lumineux sans néon agressif.
- [ ] `break_room` : espace détente chaleureux (distributeur, fontaine, assises), écran de pause visible.
- [ ] `storage` : rayonnages alignés, zones de palettes et marquages au sol nets.
- [ ] `delivery_zone` : quai lisible, porte de service, marquages de sécurité sobres, liaison claire avec `storage`.
- [ ] `parking_part_1` : places tracées nettes, bordures, butées, passage piéton vers l'entrée.
- [ ] `parking_part_2` : extension cohérente mais distincte de `parking_part_1` (numérotation/marquages/végétation différents).
- [ ] Les 10 salles restent dans leur emprise 14 × 8 m, sans mur manquant, sans objet qui dépasse sur la salle voisine.
- [ ] Au déverrouillage, la transition est lisible et non bloquante (apparition douce, aucun pop brutal, aucun élément qui reste en place).
- [ ] La salle inspectée (panneau ouvert) est entourée du cadre doré `RoomSelectionOutline` lisible, sans scintillement ; le panneau de prix reste lisible.

## 4. Caméra et contrôles

- [ ] Glisser-déposer souris (bouton droit ou milieu) : déplacement fluide et amorti, indépendant du framerate.
- [ ] Molette souris : zoom borné entre les limites prévues, sans traverser le sol ni perdre le magasin.
- [ ] Clavier ZQSD/WASD et flèches : déplacement amorti, bornes de map respectées.
- [ ] Tactile : glisser à un doigt pour déplacer, pincement à deux doigts pour zoomer (si écran tactile disponible).
- [ ] Un recentrage automatique sur une salle s'interrompt dès que le joueur déplace ou zoome manuellement.
- [ ] La rotation ou l'inclinaison liée au zoom (si activée) reste lisible et ne retourne pas la vue.

## 5. Mode construction debug (F9 uniquement)

- [ ] Aucune interface joueur de placement n'est visible hors mode debug (règle `AGENTS.md` respectée : grille logique invisible en jeu normal).
- [ ] `F9` affiche la grille de construction (fond quadrillé anti-aliasé de `build_grid.gdshader` + cases d'état) ; `F9` à nouveau la masque.
- [ ] Le fantôme 3D est aligné sur le pivot réel et sur les cases de la grille, avec contour Fresnel lisible et flèche d'orientation.
- [ ] Fantôme valide : teinte positive douce ; fantôme invalide : teinte négative et refus clair (micro-secousse ou signal visuel), sans scintillement.
- [ ] `R` fait pivoter le fantôme par crans propres ; `Échap` ou clic droit annule le placement sans déplacer le mobilier existant.
- [ ] Les emprises au sol (dalles d'occupation) restent stables pendant le déplacement et ne clignotent pas.

## 6. Éclairage, heure et météo

- [ ] Jour : lumière clé chaude-neutre, ombres douces, blancs non brûlés, noirs non bouchés, saturation sobre.
- [ ] Crépuscule : transition douce (≈ 0,6 s) sans saut de couleur ; lampadaires et lumières intérieures prennent le relais.
- [ ] Nuit : intérieurs lisibles, extérieur bleu-froid, aucune zone totalement noire illisible.
- [ ] Pluie : rideau visible à l'extérieur, masqué à l'intérieur des salles ; pas de particules traversant le toit ou le sol.
- [ ] Brouillard : nappe légère en bordure de map, séparation avant-plan/arrière-plan sans masquer les salles.
- [ ] Orage : éclairs brefs, sans accumulation de lumière ni gel d'image.

## 7. HUD et panneaux

- [ ] La barre supérieure regroupe le niveau, les soldes, la réputation, les clients, la date et les réglages. Le solde passe brièvement au vert à l’encaissement. Les avertissements restent lisibles sous la barre.
- [ ] Les six raccourcis partagent une barre basse. Le raccourci actif est surligné, les contrats en cours ont un compteur et un second appui ferme la vue active. Les panneaux laissent la barre accessible.
- [ ] Clic sur le badge de niveau : la page NIVEAU s'ouvre avec le grand badge circulaire centré (lunette bleu-gris, piste à crans, liseré doré, disque bleu nuit, « LVL » et numéro dorés, arc en dégradé turquoise → bleu à tête lumineuse étoilée, or au niveau max) suivi de l'XP du niveau, l'XP totale, l'XP restante et le bonus de vitesse ; fermeture par croix, clic extérieur ou `Échap`. Ligne `AIDE` dans GESTION DE LA PARTIE : commandes, vitesses ×1/×2/×4, cadeau du jour, recentrer la caméra.
- [ ] Les cinq onglets tiennent sur une ligne. Le menu Boutique laisse l’Accueil visible et le défilement d’une liste longue ne déclenche aucun achat.
- [ ] Vérifier que le compte à rebours continue dans Contrats et que le raccourci Employés affiche le personnel en premier.
- [ ] La fiche montre le prix ou l’état de chaque module. Un repère suit le fantôme lors des déplacements et disparaît après l’achat ou la fermeture de la fiche.
- [ ] Les boutons Personnel et Modules permutent les vues de l’Accueil et de l’Atelier principal. Les techniciens sont gérés dans l’Accueil jusqu’à la construction de l’Atelier. Changer de vue annule la confirmation et efface le fantôme.
- [ ] Vérifier que les établis au niveau maximum occupent une seule ligne et que les autres restent améliorables séparément.
- [ ] Dans les réglages, tester le volume, la coupure et la réactivation des sons. Vérifier la persistance du volume et l’espacement des effets d’encaissement à vitesse ×4.
- [ ] Panneau de pièce : aperçu 720×300 net et non vide pour chacune des 10 salles ; `parking_part_1` et `parking_part_2` sont visuellement différents.
- [ ] Panneau GESTION DE LA PARTIE : « Enregistrer la partie » (`ENREGISTRER`) et « Réinitialiser la partie » (`RÉINITIALISER`) ; `RÉINITIALISER` affiche la confirmation « Réinitialiser la partie ? » (avertissement, « Cette action est irréversible. », `ANNULER` / `EFFACER ET RECOMMENCER`) ; un second clic sur `RÉINITIALISER` n'efface rien.
- [ ] Textes secondaires lisibles (≥ 12 px, contraste ≥ 4,5:1), focus clavier/manette visible sur tous les boutons.
- [ ] Icônes, portraits et main du tutoriel dessinés procéduralement (`HudGlyph`, `HudPortrait`, `PointingHand`) ; boutons en `StyleBoxFlat` ; pictogrammes de pièce au sol issus de `assets/ui/room_icons/` (aucune texture APK).

## 8. Aperçus de salles, export et propreté

- [ ] Générer les aperçus avec `godot --path Godot --rendering-driver vulkan --script res://tools/room_preview_gen.gd` : 10 images 720×300 rendues, 10 uniques, code de sortie 0.
- [ ] Vérifier que les dix aperçus exportés dans `assets/ui/room_previews/` font 720×300, sont distincts et s’affichent dans le panneau CONSTRUIRE.
- [ ] Vérifier `export_presets.cfg` : les trois sons WAV, les 10 aperçus et les 11 pictogrammes de sol originaux `assets/ui/room_icons/*.png` sont dans `export_files` ; aucune entrée `assets/apk_game/` ni `apk_asset_library.gd` ; aucun shader `character_pose.gdshader` ; `ApkGallery`, `apk_gallery.gd`, `tests/*`, `tools/*` et `apk_local/*` n'y sont pas.
- [ ] Personnages : tous viennent de `CharacterKit` (rig modulaire original, aucun GLB APK de personnage) ; tenues de rôle lisibles (technicien : gilet jaune + casque blanc + badge ; gérant : polo orange + casquette + badge ; caissier : tenue crème + tablier vert + casque micro), coiffures variées, lunettes, barbes et sacs, clignement des yeux, animation de marche/assise/travail sans déformation.
- [ ] Vérifier qu'aucun fichier de cache (`Godot/.godot/`, `Godot/tmp/`, `user://`) ni capture temporaire n'est suivi par Git.
- [ ] Noter explicitement dans le compte rendu que `assets/apk_game/` reste présent sur disque (112 GLB dont 29 `ch_*`, 47 PNG sources conservés, non exportés et non chargés ; risque juridique documenté dans `CREDITS.md`) tant que la validation utilisateur n'a pas autorisé sa suppression complète.

## Critères bloquants (arrêt immédiat)

- Erreur de parsing GDScript, référence `res://` cassée ou échec du smoke test / test de grille.
- Aperçu de salle vide, corrompu, ou identique entre deux salles.
- Objet traversant un mur ou un comptoir, salle hors de son emprise, personnage bloqué.
- Fantôme de placement décalé par rapport à la grille ou impossible à annuler.
- Modification de la vraie sauvegarde `user://savegame.json` par un test ou un outil.
