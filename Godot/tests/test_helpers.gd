extends RefCounted
## Outils de test partagés par les tests et les outils de capture/mesure (hors export).
## Ils ne sont jamais chargés par le jeu.

static func add_full_money(game: TycoonGame) -> bool:
	game._add_money_no_notify(1000000.0)
	game._notify()
	game._toast("+1 000 000 € ajoutés (test).", "reward")
	return true

static func add_full_reputation(game: TycoonGame) -> bool:
	game.reputation = TycoonGame.MAX_REPUTATION
	game._notify()
	game._toast("Réputation au plafond (%d) (test)." % int(TycoonGame.MAX_REPUTATION), "reward")
	return true
