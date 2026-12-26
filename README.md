# Sgommata!

<img src="docs/icona.png" width="120" alt="Icona di Sgommata!">

Gioco di kart arcade per Android: 11 piste, 20 piloti, 20 kart, oggetti, drift e gare con amici sulla stessa rete Wi-Fi.

## Giocare
1. Dalla pagina **Releases** scarica `Sgommata.apk` e installalo (solo la prima volta).
2. Da lì in poi basta il pulsante **AGGIORNA** nella schermata iniziale.

Per giocare insieme serve a tutti la stessa versione.

## Sviluppare
Serve [Godot 4.8](https://godotengine.org/download). Le istruzioni complete, valide anche per gli assistenti IA, sono in [AGENTS.md](AGENTS.md); l'elenco degli script è in [docs/MAPPA.md](docs/MAPPA.md).

    export GODOT=/percorso/di/godot
    $GODOT --headless --path . --import    # la prima volta
    tests/tutte.sh                         # tutte le prove

## Da fare
Gran Premio, Time Trial, bot migliori, una musica per pista, 16 kart e 16 piloti con modelli propri, gioco via Internet.

## Pubblicazione automatica
`.github/workflows/pubblica.yml` usa due segreti del repository (Settings, Secrets and variables, Actions): `KEYSTORE_B64` (chiave di firma in base64) e `KEYSTORE_PASSWORD`. Senza, gli aggiornamenti dal gioco funzionano ma l'APK non viene rigenerato.
