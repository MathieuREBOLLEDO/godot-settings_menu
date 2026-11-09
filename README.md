# Settings Menu (addon Godot 4.4+)

Menu de réglages du joueur, le même d'un jeu à l'autre ; chaque jeu choisit
ses actions, ses icônes de touches et son apparence. GDScript typé, aucune
dépendance.

Onglets : **Controls** (premier), **Audio**, **Graphics**, **Game**.

| Onglet | Réglages |
|---|---|
| Controls | Une ligne par action : touche du clavier (ou souris) et bouton de la manette. Choisir une touche, appuyer sur la nouvelle (Échap annule, 6 s sans rien : annulé). Une touche déjà prise par une autre action : les deux échangent. Icônes Xbox ou PlayStation selon la manette branchée. |
| Audio | Volume général, musique, sons et bruitages, voix : un curseur par bus (Master, Music, SFX, Voice). Un bus absent cache son curseur. 0 coupe le bus. |
| Graphics | Affichage (fenêtré, sans bordure, plein écran exclusif), résolution (les tailles plus grandes que l'écran sont cachées), pixels nets (agrandissement entier), synchro verticale, images par seconde, luminosité, contraste. |
| Game | Langue (Auto ou les langues du jeu), tremblements de l'écran, réduire les flashs, vibrations de la manette, zone morte du stick, partager les stats (si l'addon QA et ses stats sont là), et les options propres au jeu. |

Pied du menu : aide du réglage sous le focus ou la souris, **Reset tab**
(l'onglet revient à ses valeurs par défaut), **Back** (aussi Échap,
ui_cancel ou B). Onglets : clic, LB / RB (L1 / R1), Page précédente /
suivante. Tout se fait au clavier, à la souris ou à la manette.

## Installer

1. Sous-module `addons/settings_menu` (dépôt
   github.com/MathieuREBOLLEDO/godot-settings_menu), ou copie du dossier.
   project_init l'installe avec les autres addons.
2. Activer le plugin : autoload **Settings** et paramètre du projet
   `settings_menu/config`. Le placer juste après DebugMenu s'il y en a un.
3. Créer un **SettingsConfig** (.tres) et mettre son chemin dans
   `settings_menu/config`.
4. Bus audio Music, SFX, Voice (`default_bus_layout.tres`) ; envoyer la
   musique sur Music, les sons sur SFX, les voix sur Voice.
5. Un bouton qui appelle `Settings.open_menu()` dans le menu de démarrage
   et dans le menu pause.

## SettingsConfig

- `tabs` : onglets et ordre (`controls`, `audio`, `graphics`, `game`).
- `actions` : actions de l'InputMap qu'on peut changer, dans l'ordre. Seule
  la première touche du clavier et le premier bouton de la manette de chaque
  action se changent ; les autres restent.
- `icons` : un **InputIcons** (planche + zone de chaque icône ; noms :
  `key_A`, `key_Space`, `mouse_left`, `xbox_a`, `ps_cross`, `pad_dpad_up`,
  `pad_left_stick`, `xbox_lt`, `ps_l2`...). `black_is_transparent` pour une
  planche dessinée sur fond noir. Sans icône : le nom de la touche.
- `default_pad_style` : `xbox` ou `ps` quand aucune manette n'est branchée.
- `buses` : bus de chaque curseur.
- `resolutions` : tailles proposées en fenêtré (la taille du projet est
  ajoutée).
- `languages` : langues proposées (vide : réglage caché).
- `custom_options` : options du jeu dans l'onglet Game, `{"game/hint": true}`
  (bool : Oui / Non ; nombre : curseur de 0 à 1). Lues par
  `Settings.get_value("game/hint")`.
- `texts` : textes ajoutés ou remplacés par langue,
  `{"fr": {"SETTINGS_ACTION_JUMP": "Sauter"}}`.
- Apparence : `color_*` (fond, panneau, filet, texte, texte estompé, un seul
  accent, texte sur l'accent, couleurs de sens), `font`, `font_mono`
  (valeurs), tailles, arrondi, `icon_size` (hauteur des icônes, mettre la
  hauteur des touches de la planche pour un pixel art net). Ou
  `theme_override` pour un Theme complet (variantes : SettingsTab,
  SettingsPrimary, SettingsTitle, SettingsOverline, SettingsHelp,
  SettingsValue, SettingsCaption, SettingsKey).

## Textes

Clés `SETTINGS_*` (settings_texts.gd : anglais, la référence, et
français). Ordre de recherche : traduction du projet (`tr()`), textes du
jeu (`SettingsConfig.texts`), table de l'addon dans la langue en cours, puis
anglais. Réglage `audio/master` -> `SETTINGS_AUDIO_MASTER`, son aide
`SETTINGS_AUDIO_MASTER_HELP`. Action `jump` -> `SETTINGS_ACTION_JUMP`.

## API (autoload Settings)

```gdscript
Settings.open_menu()                       # rend le menu ; signal menu_closed
Settings.get_value("audio/music")          # 0 à 1
Settings.set_value("display/brightness", 1.2)
Settings.changed.connect(func(key, value): ...)
Settings.bindings_changed.connect(...)     # touches changées
Settings.rebind(&"jump", "keyboard", event) # rend l'action échangée, sinon &""
Settings.reset_bindings()
Settings.vibrate(device, weak, strong, duration)  # réglée par game/vibration
Settings.text("SETTINGS_BACK")
Settings.pad_style()                       # "xbox" ou "ps"
```

Fichier : `user://settings.cfg` (`Settings.file_path`). Seuls les réglages
changés par le joueur et les touches différentes du projet y sont écrits :
un changement des valeurs par défaut du jeu atteint tous les joueurs qui ne
les ont pas touchées. Enregistré à la fermeture du menu et du jeu
(`save()` pour forcer). Lu et appliqué au lancement ; le mode d'affichage
et la résolution ne changent la fenêtre que si le joueur les a réglés.

Pour d'autres addons (métadonnées d'Engine) : `settings_screen_shake`
(0 à 1) et `settings_reduce_flashes` (bool). game_feel les lit (FeelShake,
FeelScreenFlash).

Luminosité et contraste : un filtre plein écran (screen/screen_filter.gdshader,
couche 128), affiché seulement s'ils ne sont pas à 100 %.

## Tests

Dans un jeu qui a l'addon et le test runner (ProjetGringo) :
`.\tests\run_tests.ps1 -Dir res://addons/settings_menu`. Carte :
tests/impact.md. Les tests prennent une instance à part et un fichier à
part : ni le fichier du joueur ni l'autoload ne sont touchés.
