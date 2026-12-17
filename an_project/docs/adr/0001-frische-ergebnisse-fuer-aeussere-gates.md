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
  bei einem Einzelentwickler sind das rund vier Minuten Wartezeit je Merge statt null.
- **Negativ / in Kauf genommen:** `check: Bezugsweg von aussen` läuft damit auch im
  Merge-Kandidaten. Steht das veröffentlichte Paket gerade auf einem kaputten Stand, blockiert
  die Queue genau die Änderung, die ihn repariert — das ist die Zirkularität aus
  `000-000-0117`, und sie wird durch diese Entscheidung **schärfer**, nicht milder. Ihre
  Auflösung gehört dorthin.
- **Offen bis zur Freigabe:** Die Merge Queue ist eine Änderung am Ruleset `master-schutz` und
  an den Repository-Einstellungen. Sie ist hier entschieden, aber noch **nicht geschaltet** —
  der Eingriff in eine Schutzregel wird nach dem Protokoll aus `000-000-0117` vorgenommen, mit
  festgehaltenem Vorher-Zustand.
