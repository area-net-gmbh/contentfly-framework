# ADR 0003: Der dokumentierte Bezugsweg kommt ohne die GitHub-REST-API aus

- **Status:** accepted
- **Datum:** 2026-12-17

## Kontext

`check: Bezugsweg von aussen` ist seit `000-000-0051` ein Pflicht-Check und seit ADR 0002 auch
einer geblieben. Viermal ist er ohne Zutun rot geworden (2026-09-29, zweimal am 2026-11-27,
2026-12-17), jedes Mal mit `Host key verification failed` beim Klon von
`git@github.com:…-dist.git` — obwohl die konfigurierte URL HTTPS ist und der Lauf seit
`000-000-0087` bewusst **keinen** Schlüssel hat. Seit die Merge Queue an ist (ADR 0001) wirft ein
solcher Fehlschlag den Pull Request aus der Warteschlange, statt nur ein rotes Häkchen zu setzen.

## Entscheidung

Die `composer.json`, die `an_project/docs/runbook.md` einem neuen Projekt vorgibt und die
`tools/ci/bezugsweg-pruefen.sh` bei jedem Lauf nachbaut, trägt ab jetzt **`"no-api": true`** am
Paket-Repository und **`"github-protocols": ["https"]`** unter `config` — der Bezug läuft damit
ohne die GitHub-REST-API und ohne jede Möglichkeit, auf SSH auszuweichen.

## Begründung

Die Ursache ist in Composer nachgelesen, nicht vermutet (2.10.3): `GitHubDriver::initialize()`
fragt die API nach den Metadaten; antwortet sie mit 401, 403 oder 404, ruft `getContents()`
`attemptCloneFallback()` auf, und das nimmt `generateSshUrl()` — **fest verdrahtet, ohne
Protokollwahl**. Unangemeldet zählt GitHub den Lauf gegen 60 Anfragen pro Stunde und IP, und
Actions-Runner teilen sich ihre IPs. `no-api` lässt den Treiber sofort auf den Git-Treiber mit
der konfigurierten HTTPS-URL springen (Zeile 82-85), sodass Schritt 1 und damit auch der Fallback
entfällt; `github-protocols` deckt den Rest ab, weil der Git-Treiber die Protokolle sonst der
Reihe nach durchgeht und `ssh` in der Voreinstellung steht. Im Container mit leerem
`known_hosts` gemessen: heute `Host key verification failed`, nur mit `no-api`
`via https, ssh protocols` und wieder derselbe Fehler, mit beiden Zeilen
`via https protocols, aborting` — kein SSH mehr.

## Erwogene Alternativen

- **Den Host-Key von `github.com` hinterlegen** (der ursprüngliche Vorschlag in `000-000-0107`):
  **gemessen wirkungslos.** Mit den drei gegen `docs.github.com` verifizierten Schlüsseln aus
  `api.github.com/meta` in `known_hosts` geht die Host-Key-Prüfung durch und der Klon scheitert
  eine Zeile später an `Permission denied (publickey)` — ein öffentliches Repository ist über SSH
  ohne Schlüssel trotzdem nicht lesbar. Ein Host-Key tauscht die Fehlermeldung aus, nicht das
  Ergebnis.
- **`${{ github.token }}` als `COMPOSER_AUTH` in den Job geben:** hebt die Quote auf 1000/h, aber
  beseitigt den Fehlschlag nicht — und sie widerspricht der Zusage aus `000-000-0087`, dass dieser
  Lauf ohne Zugang funktioniert. Was ein Token braucht, kann ein fremdes Projekt nicht nachfahren;
  dann prüfte das Gate einen Weg, den die Doku nicht beschreibt.
- **`"allow-git-fallback": false`:** macht die Meldung ehrlich (`Fallback to git driver disabled`)
  statt irreführend, aber der Lauf bleibt rot. Behebt die Verwechslungsgefahr, nicht die Ursache.
- **Den Lauf bei diesem Fehlerbild wiederholen:** genau der Re-Run-Reflex, gegen den
  `000-000-0107` geschrieben ist — wer dreimal grundlos neu startet, startet auch den vierten
  neu, der echt war.
- **Nichts ändern und den Fehlschlag nur melden statt blockieren:** das ist `000-000-0119` und
  bleibt davon unberührt. Es behandelt die Folge; diese Entscheidung behandelt die Ursache.

## Konsequenzen

- **Positiv:** Der dokumentierte Bezugsweg hängt nicht mehr an einer unangemeldeten API-Quote,
  die sich dieses Projekt mit jedem anderen GitHub-Actions-Nutzer derselben IP teilt. Der
  Pflicht-Check aus ADR 0002 kann aus diesem Grund keinen Merge mehr verhindern. Die Zusage aus
  `000-000-0087` — kein Zugang nötig — gilt stärker als vorher, weil jetzt auch keine Quote mehr
  dazwischenhängt.
- **Negativ / in Kauf genommen:** Die Metadaten kommen aus einem Spiegel-Klon statt aus der API.
  Das `dist`-Repository ist 1,4 MB gross und der Klon landet in `~/.composer/cache/vcs`. Zwei
  Zeilen mehr in der `composer.json`, die jedes Projekt mitschreibt, samt der Pflicht, sie zu
  erklären — sonst sieht es nach Zauberei aus.
- **Am Download ändert sich nichts.** `no-api` betrifft die Metadaten, `preferred-install` den
  Download; im Lock steht weiterhin die `zipball`-URL. `preferred-install: source` bleibt
  abwesend, und die Begründung aus `000-000-0087` gilt unverändert — diese Entscheidung revidiert
  sie nicht.
- **Offen:** Ob der Fehlschlag auch ohne Ratenlimit auftreten kann — 401 und 404 nehmen denselben
  Pfad. Für das Ergebnis ist das gleichgültig, weil `no-api` alle drei Auslöser gemeinsam
  entfernt; für eine Diagnose am nächsten Vorfall wäre es der erste Blick.
