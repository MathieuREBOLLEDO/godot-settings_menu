@tool
class_name SettingsConfig
extends Resource

## Ce que chaque jeu règle pour son menu Settings : onglets, actions qu'on
## peut changer, bus audio, icônes des touches et apparence. Fichier .tres du
## jeu, déclaré dans le paramètre du projet settings_menu/config. Sans fichier,
## l'addon prend ces valeurs par défaut.

@export_group("Tabs")
## Onglets dans l'ordre : controls, audio, graphics, game.
@export var tabs: PackedStringArray = ["controls", "audio", "graphics", "game"]

@export_group("Controls")
## Actions de l'InputMap qu'on peut changer, dans l'ordre d'affichage.
@export var actions: Array[StringName] = []
## Icônes des touches (sinon le nom de la touche dans une capsule).
@export var icons: InputIcons
## Style des boutons de la manette quand aucune n'est branchée : xbox ou ps.
@export_enum("xbox", "ps") var default_pad_style: String = "xbox"

@export_group("Audio")
## Bus de chaque curseur de volume (un bus absent cache son curseur).
@export var buses: Dictionary = {
	"master": "Master", "music": "Music", "sfx": "SFX", "voice": "Voice",
}

@export_group("Graphics")
## Résolutions proposées en fenêtré (les plus grandes que l'écran sont cachées).
@export var resolutions: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3840, 2160),
]

@export_group("Game")
## Langues proposées (codes de TranslationServer) ; vide : réglage caché.
@export var languages: PackedStringArray = ["en", "fr"]
## Réglages propres au jeu, dans l'onglet Game : clé -> valeur par défaut
## (bool : bouton On/Off, float : curseur de 0 à 1). Ex. {"game/controls_hint": true}.
## Lus par Settings.get_value(clé).
@export var custom_options: Dictionary = {}
## Textes ajoutés ou remplacés : {"fr": {"SETTINGS_ACTION_JUMP": "Sauter"}}.
## Une traduction du projet (tr()) passe avant.
@export var texts: Dictionary = {}

@export_group("Look")
## Thème complet : remplace celui construit avec les couleurs ci-dessous.
@export var theme_override: Theme
@export var color_background: Color = Color(0.05, 0.05, 0.07, 0.82)
@export var color_panel: Color = Color(0.11, 0.11, 0.14)
@export var color_raised: Color = Color(0.17, 0.17, 0.21)
@export var color_line: Color = Color(0.3, 0.3, 0.36)
@export var color_text: Color = Color(0.93, 0.93, 0.95)
@export var color_text_dim: Color = Color(0.6, 0.6, 0.66)
## Accent unique : focus, sélection, bouton principal.
@export var color_accent: Color = Color(0.36, 0.64, 1.0)
## Texte posé sur l'accent.
@export var color_on_accent: Color = Color(0.05, 0.07, 0.1)
@export var color_good: Color = Color(0.45, 0.85, 0.5)
@export var color_bad: Color = Color(1.0, 0.42, 0.38)
## Lignes du fond (atmosphère).
@export var color_pattern: Color = Color(1.0, 1.0, 1.0, 0.035)
## Police des textes (vide : police du thème du projet).
@export var font: Font
## Police des valeurs (pourcentages, résolutions).
@export var font_mono: Font
@export var font_size: int = 18
@export var title_size: int = 34
@export var corner_radius: int = 4
## Taille des icônes de touches (pixels).
@export var icon_size: int = 32
