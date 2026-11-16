# Features

Registre des fonctionnalités de l'addon : une fiche par fonction, avec son
but, ses interactions et les documents qui la décrivent. Lu par Project Hub
(onglet Features), au même format que le mecaniques.md d'un jeu. Tenu à
jour par Claude quand il crée, change ou coupe une fonction.

Format d'une fiche (garder les noms de champs, une ligne chacun) :
- `type` : famille de la fonction (onglet, menu, intégration, propre au jeu).
- `parent` : titre de la fiche qui la regroupe (facultatif).
- `statut` : à définir, à faire, en cours, à retravailler, fait ou coupé.
- `but` : à quoi elle sert, en une phrase.
- `commandes` : gestes ou raccourcis, « ; » entre deux.
- `relations` : une sous-ligne par interaction, « ce qu'on touche → effet ».
- `liens` : autres fiches liées, par leur titre.
- `docs` : fichier.md › section ; « ; » entre deux.
- `tests` : noms des fichiers de test, « ; » entre deux (facultatif).
- `projets` : projets pour lesquels la fonction est propre, « ; » entre
  deux. Sans ce champ, la fonction est commune à tous les jeux.

## Menu de réglages
- type : menu
- statut : fait
- but : le même menu de réglages du joueur d'un jeu à l'autre, au clavier, à la souris ou à la manette.
- commandes : LB / RB ou Page précédente / suivante : onglet ; Échap ou B : retour
- relations :
  - Pied → aide du réglage sous le focus, Reset tab, Back
  - Fichier user://settings.cfg → seuls les réglages changés par le joueur
- docs : README.md
- tests : test_settings_menu

## Contrôles
- type : onglet
- parent : Menu de réglages
- statut : fait
- but : changer la touche du clavier et le bouton de la manette de chaque action.
- relations :
  - Touche déjà prise → les deux actions échangent
  - Manette branchée → icônes Xbox ou PlayStation
  - Échap ou 6 s sans rien → annulé
- docs : README.md
- tests : test_input_events ; test_settings

## Audio
- type : onglet
- parent : Menu de réglages
- statut : fait
- but : un curseur par bus (Master, Music, SFX, Voice).
- relations :
  - Bus absent → son curseur est caché
- docs : README.md
- tests : test_settings

## Graphismes
- type : onglet
- parent : Menu de réglages
- statut : fait
- but : affichage, résolution, pixels nets, synchro verticale, images par seconde, luminosité, contraste.
- relations :
  - Luminosité et contraste → filtre plein écran, seulement s'ils ne sont pas à 100 %
- docs : README.md
- tests : test_settings

## Jeu
- type : onglet
- parent : Menu de réglages
- statut : fait
- but : langue, tremblements de l'écran, flashs, vibrations, zone morte, stats et options du jeu.
- relations :
  - Tremblements et flashs → lus par game_feel
  - Partager les stats → consentement de l'addon QA
  - custom_options → options propres au jeu
- docs : README.md
- tests : test_settings

## Configuration par jeu
- type : intégration
- statut : fait
- but : chaque jeu choisit ses onglets, ses actions, ses icônes, ses langues et son apparence dans un SettingsConfig.
- relations :
  - InputIcons → planche d'icônes des touches
  - texts → textes ajoutés ou remplacés par langue
  - Apparence → couleurs, polices, tailles, ou un Theme complet
- docs : README.md › SettingsConfig
- tests : test_settings

## API Settings
- type : intégration
- statut : fait
- but : lire et écrire les réglages depuis le jeu, ouvrir le menu, faire vibrer la manette.
- relations :
  - Settings.changed, bindings_changed → le jeu suit les changements
- docs : README.md › API (autoload Settings)

## Réglages de Gringo
- type : propre au jeu
- statut : fait
- but : le menu de réglages de Gringo.
- relations :
  - Actions → move_left, move_right, up, down, jump, run, stomp, dash, throw_hat
  - Option du jeu → game/controls_hint (contrôles à l'écran, aussi dans le debug menu)
- projets : ProjetGringo
