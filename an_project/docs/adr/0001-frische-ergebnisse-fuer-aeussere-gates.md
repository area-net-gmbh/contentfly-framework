# ADR 0001: Gates gegen eine äussere Quelle laufen unmittelbar vor dem Merge erneut

- **Status:** accepted
- **Datum:** 2026-12-17

## Kontext

Von den acht erforderlichen Checks sind drei keine reine Funktion des Baums: `check: composer
audit` prüft gegen die Advisory-Datenbank, `check: Lock-Format` gegen die verfügbaren
Composer-Fassungen, `check: Bezugsweg von aussen` gegen das veröffentlichte Paket. Ihr Ergebnis
kann sich ohne jeden Commit ändern, GitHub behandelt ihr grünes Häkchen aber wie jedes andere —
unbegrenzt gültig. Am 2026-11-06 wurde PR #120 deshalb auf Check-Ergebnissen vom 02.11. gemergt,
obwohl seit dem 04.11. zehn `symfony/*`-Advisories offen waren und sechs Zeitplan-Läufe das
täglich gemeldet hatten (`000-000-0112`).

## Entscheidung

Für die drei Checks gegen eine äussere Quelle gilt ein grünes Ergebnis nur für den Zeitpunkt
seiner Erhebung. Sie müssen **unmittelbar vor dem Merge erneut laufen**; umgesetzt wird das über
die **Merge Queue** von GitHub (`merge_group`-Auslöser in `pipeline.yml` plus die Regel
`merge_queue` im Ruleset `master-schutz`), die die erforderlichen Checks auf dem
Merge-Kandidaten noch einmal fährt.

## Begründung

Die Merge Queue ist die einzige der drei im Task erwogenen Möglichkeiten, die den Defekt
tatsächlich trifft: Sie erhebt das Ergebnis am Merge-Kandidaten in dem Moment, in dem gemergt
wird, und die Audit-Prüfung liest die Advisory-Datenbank zur Laufzeit. Damit ist Veraltung
strukturell ausgeschlossen statt nur unwahrscheinlich gemacht.

## Erwogene Alternativen

- **„Require branches to be up to date" einschalten
  (`strict_required_status_checks_policy: true`):** verworfen, weil am Vorfall **nachgemessen
  wirkungslos**. Zwischen dem 2026-11-01 und dem Merge von #120 hat `master` keinen einzigen
  Commit bekommen — der einzige Eintrag im Fenster ist #120s eigener Merge-Commit `8ed4a1f9`.
  Der Branch war durchgehend „up to date", der Schalter hätte keinen neuen Lauf erzwungen und
  das Häkchen vom 02.11. hätte unverändert gezählt. Er behebt Veraltung gegenüber `master`,
  nicht gegenüber der Aussenwelt.
- **Höchstdauer für ein Check-Ergebnis:** verworfen, weil GitHub das nicht anbietet. Ein
  erforderlicher Check hat kein Verfallsdatum; es gäbe nur den Nachbau über einen Bot, der
  alte Ergebnisse überschreibt — mehr bewegliche Teile als die Merge Queue, für dieselbe
  Aussage.
- **Nur auf den täglichen Lauf plus Meldung verlassen:** verworfen als alleinige Lösung. Die
  Meldung (`tools/ci/zeitplan-melden.sh`) schliesst die Lücke zwischen Befund und Mensch, aber
  sie hängt an Disziplin: Zwischen 06:00 UTC und dem nächsten Merge bleibt ein Fenster, in dem
  niemand das Issue gelesen haben muss. Sie bleibt als zweite Schicht, nicht als erste.

## Konsequenzen

- **Positiv:** Ein Merge kann die drei äusseren Gates nicht mehr mit veralteten Ergebnissen
  passieren. Der Fall vom 06.11.2026 ist damit nicht mehr möglich, nicht nur
  unwahrscheinlicher.
- **Positiv:** Die Queue fährt den Kandidaten aus Branch **und** aktuellem `master`, womit die
  Begründung für „Require branches to be up to date" endgültig entfällt — ohne dessen Kosten.
- **Negativ / in Kauf genommen:** Der Merge läuft nicht mehr sofort, sondern über die Queue;
  bei einem Einzelentwickler ist das Wartezeit je Merge statt null. **Nachgemessen am ersten
  Kandidaten-Lauf** (PR #143, Lauf `50009950135`): 08:25:45 → 08:30:37 UTC, also **4m52s**, Merge
  um 08:30:50. Die ursprünglich angesetzten „rund vier Minuten" waren knapp gerechnet; die
  Grössenordnung stimmt.
- **Negativ / in Kauf genommen:** `check: Bezugsweg von aussen` läuft damit auch im
  Merge-Kandidaten. Steht das veröffentlichte Paket gerade auf einem kaputten Stand, blockiert
  die Queue genau die Änderung, die ihn repariert — das ist die Zirkularität aus
  `000-000-0117`, und sie wird durch diese Entscheidung **schärfer**, nicht milder.
  **Beantwortet mit ADR 0002** (2026-12-17): Der Check bleibt erforderlich, weil er zur Hälfte das
  Skeleton aus dem Baum prüft und diese Hälfte sonst ungeprüft bliebe; für die Blockade gibt es
  den aufgeschriebenen Notausgang in `an_project/docs/git.md`.
- **Geschaltet am 2026-12-17, 09:02 MEZ.** Die Regel `merge_queue` steht im Ruleset
  `master-schutz` (Id `23648309`) und ist über `GET /repos/.../rules/branches/master` als
  wirksam nachgewiesen. Parameter: `merge_method: MERGE` (passend zur Merge-Methode aus
  `000-000-0051`, Squash und Rebase bleiben abgeschaltet), `grouping_strategy: ALLGREEN`,
  `check_response_timeout_minutes: 60`, `min_entries_to_merge: 1`, `max_entries_to_build: 5`.
  Nach dem Protokoll aus `000-000-0117` mit festgehaltenem Vorher-Zustand: Es ist **genau eine
  Regel dazugekommen**, keine weggefallen; die acht Pflicht-Checks, `enforcement: active`, die
  leere *Bypass list*, die Bedingung `~DEFAULT_BRANCH` und
  `strict_required_status_checks_policy: false` sind unverändert — geprüft an der Antwort der
  API, nicht an der Oberfläche.
- **Die Reihenfolge war nicht beliebig.** Der `merge_group`-Auslöser musste **vor** der Regel
  auf `master` liegen, sonst wäre jeder Pull Request in einer Warteschlange gelandet, deren
  erforderliche Checks nie berichten — auch der, der den Auslöser nachliefert. Vor dem Schalten
  wurde deshalb am Stand von `master` geprüft, dass `merge_group` im `on:`-Block steht und dass
  **alle acht** Pflicht-Checks darauf laufen: Ihre `if`-Bedingungen schliessen nur `schedule`
  und Dependabot aus, nicht `merge_group`. Ein erforderlicher Check, der auf dem
  Merge-Kandidaten nie berichtet, hält die Queue für immer an.
