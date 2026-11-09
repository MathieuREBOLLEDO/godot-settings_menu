# Carte d'impact des tests

Quand un système change : lancer ses tests pendant le travail, puis tous
les tests de l'addon (moins d'une seconde) avant d'annoncer la tâche finie,
puis les tests du jeu hôte qui l'utilisent (Gringo : `-Dir res://game/ui`).

Les tests tournent dans un jeu qui a l'addon et le test runner
(ProjetGringo, sous-module addons/settings_menu) :
`.\tests\run_tests.ps1 -Dir res://addons/settings_menu`, ou un seul test
avec `-Filter <texte>`. Instance de Settings et fichier à part
(tests/settings_fixture.gd) : le fichier du joueur et l'autoload du jeu ne
sont pas touchés ; actions, bus et état global sont remis après chaque test.

| Système (fichiers) | Ses tests | Touche aussi |
|---|---|---|
| Touches : place, fichier, noms, icônes (input_events.gd) | `-Filter input_events` | touches du menu, icônes du jeu (`-Filter every_default_key_has_an_icon`) |
| Valeurs, bornes, onglets (settings.gd set_value, _sanitize, options_for_tab, reset_tab) | `-Filter test_settings` | menu (`-Filter settings_menu`) |
| Fichier (settings.gd load_file, save, _load_bindings) | `-Filter round_trip`, `-Filter file`, `-Filter bindings_saved`, `-Filter pending_changes` | tests du jeu (fichier du joueur jamais écrit) |
| Effets (settings.gd _apply : bus, filtre, images par seconde, langue, métadonnées game_feel, zone morte) | `-Filter bus`, `-Filter filter`, `-Filter engine_settings`, `-Filter deadzone` | game_feel (FeelShake, FeelScreenFlash lisent les métadonnées) |
| Changement de touche (settings.gd rebind, _set_slot, reset_bindings) | `-Filter rebind`, `-Filter reset_bindings` | aide des contrôles du jeu (ControlsHint) |
| Textes (settings_texts.gd, settings.gd text) | `-Filter texts`, `-Filter english_text`, `-Filter french_table` | — |
| Menu (menu/*.gd) | `-Filter settings_menu` | menus Démarrer et Pause du jeu (`-Filter settings_ui`) |

## Pas couvert (à vérifier à la main)
- Rendu du menu, du thème, des icônes et du filtre de luminosité (capture
  d'écran, jeu lancé dans une fenêtre).
- Mode d'affichage, résolution, synchro verticale : sans effet en headless.
- Manette réelle : style Xbox ou PlayStation, vibrations, LB / RB.
