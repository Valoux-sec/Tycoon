# Prison Empire Tycoon : session de jeu réelle (références visuelles)

Captures prises le 2026-12-21 pendant une session de jeu réelle sur
**Prison Empire Tycoon – Idle Game** (mod 4.6.1, affiché dans l'émulateur
`crosvm.exe`, fenêtre 557 × 1014 avec la barre de titre). Le joueur a suivi le
tutoriel, construit une cellule, installé une bibliothèque en cellule 101,
recruté un cuisinier, puis parcouru les menus Employés, Peaux et Boutique.
Ces images complètent les assets extraits de l'APK dans `../prison_empire/`.

## Fichiers

| Fichier | Contenu |
| --- | --- |
| `planche_contact.png` | Planche des 21 captures, avec leur nom sous chaque vignette. |
| `palette_couleurs.png` | Nuancier commenté (interface et monde) prélevé sur les captures. |
| `01_tutoriel_gardien.png` | Dialogue d'intro du Gardien de prison (portrait 3D, texte, flèche orange) devant la vue aérienne de la prison. |
| `02_tutoriel_dialogue_2.png` | Dialogue du Gardien : un bus plein de prisonniers va bientôt arriver. |
| `03_zone_admissions.png` | Zone des admissions sans dialogue : bureaux, damier beige/gris, silhouettes et icônes vertes des arrivants. |
| `04_tutoriel_admissions_dialogue.png` | Dialogue du Gardien : les détenus doivent remplir un formulaire dans la zone des admissions. |
| `05_tutoriel_revenus_prisonniers.png` | Dialogue du Gardien (pouce levé) : chaque prisonnier génère de l'argent. |
| `06_tutoriel_main_pointeur.png` | Main pointeuse bleue sur le couloir des cellules ; HUD haut seul (argent 2 570, gain +134, gemmes 30, horloge 09:56), sans dock bas. |
| `07_cellule_101_panneau.png` | Panneau CELLULE 101 : bandeau bleu, compteurs (10, éclair 5, goutte 3), fiche LIT avec bouton AMÉLIORER 34,00 et ligne de statistiques. |
| `08_cellule_101_lit_onglets.png` | Panneau CELLULE 101 : la fiche LIT reste affichée, la main pointeuse désigne l'onglet WC surligné en vert ; grille des 8 onglets d'équipement. |
| `09_cellule_101_bibliotheque.png` | Fiche BIBLIOTHÈQUE : « Lire est un excellent passe-temps. », bouton CONSTRUIRE 58,00, statistiques billet 0 +5, durée 5,00 s, smiley vert 4. |
| `10_tutoriel_cellules_disponibles.png` | Couloir de cellules avec croix blanches sur halo vert aux emplacements libres, main pointeuse. |
| `11_tutoriel_cellule_en_construction.png` | Dialogue du Gardien : la cellule est en construction, le personnel la terminera. |
| `12_tutoriel_mission_recompense.png` | Carte mission « Récupérer 100 » surlignée en vert avec la main pointeuse ; 3 cartes missions en haut. |
| `13_vue_missions_propre.png` | Vue de jeu propre : HUD complet à 17:20, 3 missions, gain flottant « +27,91 », cellules, douches et cantine ; badges bas : employés « ! », gardiens 1/7, directeur 5/6. |
| `14_dialogue_quitter.png` | Modale bleue QUITTER LA PARTIE avec boutons NON (rouge) et OUI (vert). |
| `15_cellule_101_nuit.png` | Éclairage nocturne : panneau CELLULE 101 avec LIT sélectionné, détenus dans les lits, compteurs 15 +10 / 5 / 3, flèches gauche/droite. |
| `16_vue_laverie_cantine.png` | Vue large de nuit : laverie bleue, cantine damier beige, cuisine, couloirs, murs jaunes à bandeau bleu nuit et lampes chaudes. |
| `17_peaux_communes.png` | Menu PEaux COMMUNES : grille de personnages à débloquer, raretés I/II/III/étoile, onglets POR RAREZAS / POR EMPLEADOS. |
| `18_employes.png` | Menu EMPLOYÉS : 9/35, 45,00/H, cartes GARDIENS, CUISINIERS et AGENTS DE NETTOYAGE, boutons verts RECRUTER, effectifs et totaux en rouge avec triangle d'alerte. |
| `19_vue_couloir_prisonniers.png` | Vue de jeu à 15:53 : prisonniers et gardien dans le couloir des cellules, prisonnier entouré d'une jauge circulaire verte, icônes « ! ». |
| `20_boutique_managers.png` | Boutique « MANAGERS TEMPS HORS LIGNE » : bandeau vert, cartes DIRECTEUR 29,99 €, DIRECTRICE ADJOINTE 14,99 €, AGENT DE CORRECTION 6,99 €, SOUS-DIRECTEUR 3,49 €, encart 17,99 €, onglets icônes en bas et bouton X. |
| `21_vue_autobus_cantine.png` | Vue de jeu propre à 14:54 : 15 107 (+178), 3 missions, badge AUTOBUS 00:04 et jauge 1/6, cantine, cuisine et laverie, personnel, dock bas complet (chariot « ! », employés, gardiens 1/7, directeur 6/6), badge NO-ADS. |

## Structure du HUD (écrans 13, 19, 21)

- **Haut gauche** : pastille bleu nuit avec icône billets verts et montant
  (`4 402`), puis ligne de revenu en vert (`+167`) avec icône bleue. Aucune
  unité par minute n'est affichée.
- **Haut centre** : cartouche bleu `0 %` / `P. MALAMADRE` avec épingle
  (progression du pénitencier).
- **Haut droite** : gemmes dorées (`30`) avec bouton `+`, horloge (`17:20`,
  `14:54`) et bouton info `i`.
- **Sous le HUD** : jusqu'à 3 cartes missions bleu nuit, chacune avec une icône,
  un texte court, un compteur `x/3`. La mission prête passe en vert avec un
  bouton « Récupérer ».
- **Sous le compteur, à gauche** : badge `AUTOBUS` avec compte à rebours
  (`00:04`) et jauge `1/6` (vue 21) ; raccourcis coffre (`0 %`), récompense
  horaire (`1H`) et vidéo « PAS DE PUBLICITÉS ». **À droite** : cintre (peaux),
  cartes, graphe (statistiques).
- **Bas** : badge `NO-ADS` à gauche (mod), chariot jaune avec pastille rouge `!`,
  puis trois gros boutons bleu nuit : employés (badge rouge `!` sur les vues 13
  et 19, ou `1/7` selon l'état), gardiens (`1/7`), directeur (`5/6` sur la
  vue 13, `3/6` sur la vue 19, `6/6` sur la vue 21) ; engrenage au-dessus.
- **Formes** : panneaux bleu nuit à coins arrondis et contour bleu clair,
  bandeaux bleu clair (`#528ACB`), boutons d'action verts, alertes rouges avec
  triangle, accents orange et or. Texte blanc bleuté, titres en capitales
  grasses, chiffres colorés selon le signe (vert positif, rouge négatif).

## Panneaux et fiches

- **Cellule 101** (07, 08, 15) : bandeau bleu clair avec icône, titre et
  compteurs dans l'en-tête (capacité, énergie, eau) ; 8 onglets d'équipement en
  grille avec badge `+` orange ou `x1` vert, l'onglet actif étant surligné en
  vert. La fiche de l'objet montre une icône, un nom, une phrase de description,
  un bouton vert d'action avec le prix, puis une ligne de statistiques (billet,
  durée, smiley, coût énergie/eau).
- **Employés** (18) : bandeau « EMPLOYÉS » avec effectif `9/35` et coût horaire.
  Chaque carte présente un personnage 3D, un titre doré, une description, un
  bouton vert `RECRUTER` avec le prix, l'effectif `6/20` en rouge avec triangle
  d'alerte, le salaire et le total de la catégorie.
- **Boutique** (20) : panneau bleu, encart promo en haut (multiplicateur x2,
  bienvenue, coffres gratuits, `17,99 €`), bandeau vert de catégorie « MANAGERS
  TEMPS HORS LIGNE », cartes bleu nuit à portrait encadré de blanc, durée
  supplémentaire et bouton jaune avec le prix, puis barre d'onglets d'icônes en
  bas (NO-ADS actif en rouge, billets, cartes avec badge `!`, éclair, or) et
  bouton X.
- **Modale quitter** (14) : panneau bleu, titre à icône, question centrée,
  bouton rouge NON et bouton vert OUI.

## Style du monde

- Vue isométrique en coupe, sans toit, murs bas jaunes/ocres à bandeau bleu
  nuit et encadrements blancs, fenêtres et portes colorées. Les pièces ont un
  sol et un liseré de couleur par fonction : cellules vertes/turquoise, cantine
  damier beige/gris, laverie bleu clair, cuisine rouge et bois.
- Sols en damier ou en bandes, couloirs gris, inscriptions 3D blanches
  inclinées (`CELLULE`), végétation low-poly (palmiers, pelouse, collines).
- Cycle jour/nuit : la nuit, les fenêtres et lampes projettent une lumière
  orange chaude sur les murs et les sols (16).
- Personnages chibi low-poly très colorés : gardiens bleu nuit, prisonniers
  orange/beige, cuisiniers en blanc et agents d'entretien en vert (fiches 18).
- Effets flottants : billets verts à ramasser et gain `+27,91` en vert (13),
  triangles `!` jaunes, jauge circulaire verte autour d'un prisonnier (19).
- Tutoriel : grand portrait 3D du Gardien (bras croisés ou pouce levé), carte
  de dialogue blanc bleuté avec nom en bleu et mots-clés orange/bleus, flèche
  orange en bas à droite, main pointeuse bleue à contour blanc sur la cible,
  croix blanches sur halo vert aux emplacements de cellule (10).

## Palette (voir `palette_couleurs.png`)

| Rôle | Hex |
| --- | --- |
| Panneau bleu nuit (cartes) | `#21304A` |
| Fond de carte secondaire | `#182842` |
| Fond sombre / HUD | `#081018` |
| Bandeau bleu clair | `#528ACE` |
| Bouton bleu / bordure | `#39599C` |
| Bleu icône eau | `#237BA9` |
| Bouton vert RECRUTER | `#29BA31` |
| Vert icône billets | `#6BB642` |
| Rouge alerte / badge | `#D92527` |
| Rouge vif (NON) | `#FF2C31` |
| Orange bouton / accent | `#E77910` |
| Or / gemmes / titres | `#E7CB5A` |
| Texte blanc bleuté | `#E2FBFF` |
| Mur jaune ocre clair | `#CEA15D` |
| Bois / porte marron | `#7A4A27` |
| Pierre beige / sols | `#E7C27B` |
| Sol orange / toit | `#E08747` |
| Herbe / sol cellule | `#72B654` |
| Bandeau mur bleu nuit | `#075683` |
| Ombre bleu-vert | `#0D3A4D` |
| Végétation palmiers | `#50B14B` |

## Mécaniques observées

- Tutoriel scénarisé par le Gardien : la caméra glisse vers la zone à
  expliquer, les cibles utiles clignotent (icônes vertes, croix blanches), puis
  une main bleue désigne le geste à faire. Un dialogue peut être fermé avec
  `Échap` ; le mod le réaffiche parfois après une action hors tutoriel.
- Construction de cellule : emplacements marqués d'une croix blanche sur halo
  vert dans le couloir ; la construction prend du temps et le personnel la
  termine.
- Équipement des cellules : chaque objet (lit, WC, douche, climatisation, radio,
  TV, bibliothèque, ampoule) s'achète puis s'améliore par niveaux, avec un coût,
  un délai et des gains de bonheur/énergie/eau.
- Gestion du personnel : trois métiers (gardiens, cuisiniers, agents de
  nettoyage), effectif limité, coût d'embauche, salaire horaire, alertes rouges
  quand l'effectif est insuffisant.
- Missions à paliers (lit niveau 3, WC niveau 3, 3 bureaux) et récompenses à
  récupérer ; événement « autobus » de prisonniers avec compte à rebours et
  jauge `1/6` (vue 21).
- Skins de personnages par rareté et par métier, boutique d'achats (managers
  hors ligne, sans pub, bonus), mod NO-ADS intégré à l'interface.

## Pistes de transposition pour Electro Fix Tycoon (Godot)

1. **HUD** : garder le dock bas actuel à 4 tuiles et ajouter au-dessus des
   pastilles bleu nuit (argent, revenu, gemmes) et 2–3 cartes missions à
   compteur avec état « prêt » vert.
2. **Panneaux latéraux bleus** : reprendre le bandeau bleu clair titré avec
   compteurs, la grille d'onglets à badges `+`/`x1`, la fiche avec aperçu,
   description, gros bouton vert chiffré et ligne de statistiques.
3. **Employés** : cartes bleu nuit à portrait, titre doré, description, bouton
   vert, effectif en rouge avec triangle si sous le seuil, salaire et total.
4. **Tutoriel** : grand portrait en bas, carte de dialogue blanc bleuté à
   mots-clés colorés, flèche orange, main pointeuse bleue et cibles vertes.
5. **Monde** : murs jaunes à bandeau bleu nuit et liseré blanc, sols colorés par
   zone, inscriptions 3D inclinées, lumières chaudes la nuit, palmiers et
   pelouse low-poly.
6. **Feedback** : badges rouges `!` sur les boutons, gains flottants verts,
   alertes rouges explicites, jauge circulaire autour d'un personnage.
