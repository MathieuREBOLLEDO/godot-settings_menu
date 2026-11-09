# Settings Menu (addon Godot)

Menu de réglages du joueur (Controls, Audio, Graphics, Game), commun aux
jeux ; chaque jeu le règle par un SettingsConfig. GDScript typé uniquement.
Utilisation et API : README.md.

## Règles de travail
- Ne pas ajouter de systèmes ou de fonctionnalités non demandés.
- Privilégier le code simple et lisible plutôt qu'une architecture générique.
- Expliquer les choix importants et signaler les compromis.
- Ne pas modifier l'architecture sans proposer un plan avant et attendre
  validation.
- Ne pas commiter sans qu'on le demande.
- Les tests arrivent avec chaque fonction (tests/test_*.gd), et une ligne
  dans tests/impact.md pour un système nouveau ; un bug corrigé a son test.

## Contraintes de l'addon
- Aucune dépendance : ni autre addon, ni fichier du projet qui l'utilise
  (l'addon QA est seulement cherché à /root/QA, s'il existe).
- Tous les chemins en res://addons/settings_menu/...
- Godot 4.4 ou plus.
- Dépôt Git à part (github.com/MathieuREBOLLEDO/godot-settings_menu), utilisé
  comme sous-module par les jeux : un commit ici part dans ce dépôt.

## Organisation
- settings.gd : autoload Settings (valeurs, fichier, application, touches,
  textes, ouverture du menu). Les réglages sont décrits une fois dans
  _build_options() : le menu se construit depuis cette liste.
- settings_config.gd (SettingsConfig), input_icons.gd (InputIcons) :
  ressources réglées par le jeu.
- input_events.gd : outils statiques sur les touches.
- settings_texts.gd : textes anglais (référence) et français.
- menu/ : le menu (settings_menu.gd), son thème (settings_theme.gd, seul
  endroit des styles), fond, boutons de choix et de touche.
- screen/ : filtre de luminosité et de contraste.

## Règles d'interface
- Apparence entièrement dans SettingsConfig (couleurs, polices, tailles) :
  pas de couleur en dur dans les écrans.
- Un seul bouton principal (Back) ; une seule couleur d'accent, pour ce
  qu'on manipule ; couleurs de sens seulement pour un retour (échange de
  touches).
- Explications dans le pied (aide du réglage sous le focus), pas en blocs
  de texte.
- Vérifier sur une vraie capture d'écran (jeu lancé dans une fenêtre).
