# ADR 0002: `check: Bezugsweg von aussen` bleibt Pflicht-Check eines Pull Requests

- **Status:** accepted
- **Datum:** 2026-12-17

## Kontext

`check: Bezugsweg von aussen` installiert `areanet/contentfly` aus dem veröffentlichten Paket-
Repository `contentfly-framework-dist` in ein frisches Projekt und fährt es an. Sein Ergebnis
hängt damit zur Hälfte an einem Artefakt, das kein Pull Request ändern kann.

Am 2026-12-09 hat das dieses Repository für **jeden** Pull Request unmergebar gemacht: Das
veröffentlichte `v2.5.1` verlangte `phpmailer/phpmailer: ^6.10`, dessen ganze Reihe seit dem
04.12. Advisories trug, und Composer ≥ 2.9 lädt solche Fassungen bei der Auflösung nicht. Grün
wird der Check erst mit einem neuen Tag auf dist, der Tag braucht den Fix auf `master`, der Merge
braucht alle acht Pflicht-Checks — ein geschlossener Kreis, den Arbeit an einem Branch nicht
öffnet (Läufe `48252819853` und `48261209834`, `000-000-0117`).

Die Frage, die `000-000-0112` ausdrücklich offengelassen und hierher verwiesen hat: Gehört ein
Check, den ein Pull Request nicht beeinflussen kann, in dessen Pflichtliste?

## Entscheidung

**Er bleibt in der Pflichtliste.** Die Pflichtliste des Rulesets `master-schutz` behält ihre acht
Contexts. Für die Blockade gibt es stattdessen einen aufgeschriebenen, zeitlich begrenzten
Notausgang: eine Zeile im Ruleset, mit protokolliertem Anfang **und** Ende
(`an_project/docs/git.md`, *Der Notausgang — und er hat ein Ende*).

## Begründung

**Die Prämisse der Gegenposition stimmt nur zur Hälfte, und das entscheidet.** Der Check ist eine
**Kreuzprobe**, kein Test des veröffentlichten Pakets allein: Das Paket kommt von aussen, das
Projekt, in das es installiert wird, kommt aus dem Checkout. `tools/ci/bezugsweg-pruefen.sh`
kopiert dafür `.htaccess`, `bin`, `custom`, `data`, `index.php`, `plugins`, `favicon.ico` und
`robots.txt` aus dem Baum — die Wurzel dieses Repos ist zugleich das Skeleton (`007-001-0004`).

Eine Änderung an diesen Pfaden kann den Check also sehr wohl rot machen, und **kein anderer Check
sieht das**: Die Suite läuft gegen das `path`-Repository im Baum, wo `composer install` das Paket
lokal findet; `check: Vorlagen-Konfiguration` prüft nur, dass keine installierte
`custom/config.php` in die Historie gerät. `Bezugsweg` ist das einzige Gate, das das Skeleton
gegen das ausgelieferte Paket prüft.

Ihn zu verschieben hiesse, diese Hälfte der Deckung dauerhaft aufzugeben — gegen einen
Blockadefall, der in vier von fünf Advisory-Runden gar nicht auftrat (`000-000-0109`, `0111`,
`0113`, `0118`: dort liess `^7.4` die Korrektur schon zu). Ein seltener, mit einem bekannten
Handgriff lösbarer Stillstand wiegt leichter als eine ständig fehlende Prüfung.

Dazu kommt, dass die Gegenrechnung „blockiert jetzt gegen findet es spät" für die **andere** Hälfte
gar nicht aufgeht: Der Check prüft das **bereits veröffentlichte** Paket. Über das, was ein Release
veröffentlichen *wird*, sagt er in keiner Platzierung etwas. Ein früheres Finden gewinnt man durch
die Pflichtliste also nicht — man gewinnt die Skeleton-Hälfte, und nur die.

## Erwogene Alternativen

- **Aus der Pflichtliste nehmen und auf `push` nach `master` plus Zeitplan verlassen:** verworfen.
  Er läuft dort ohnehin schon (seit `000-000-0112` auch im Zeitplan), und sein rotes Ergebnis
  erreicht seit demselben Task über `tools/ci/zeitplan-melden.sh` einen Menschen. Das deckt die
  Artefakt-Hälfte ab — aber die Skeleton-Hälfte fiele aus der Vor-Merge-Prüfung heraus, und ein
  Fehler dort fällt dann erst dem auf, der das nächste Projekt aufsetzt. Genau das ist der Grund,
  aus dem es dieses Gate gibt (Skriptkopf: *Ein Weg, den niemand fährt, verrottet*).
- **Einen Bypass-Actor eintragen statt den Context zu entfernen:** verworfen. Ein Bypass-Actor hebt
  **alle** Regeln auf, nicht nur diesen Check, und er bleibt unsichtbar, solange niemand das
  Ruleset liest. Ein fehlender Context ist dagegen eine Zeile, die im Protokoll steht und die man
  vermisst.
- **Den Job nachgiebig machen (`continue-on-error`):** verworfen. Das versteckt einen wahren
  Befund — das Produkt *war* kaputt — und widerspricht dem, was dieses Projekt über Gates
  aufgeschrieben hat (`000-000-0112`: ein Gate, dessen rotes Ergebnis niemanden erreicht, ist ein
  Logbuch, kein Gate).
- **Aus dem Branch veröffentlichen, ohne Merge:** verworfen. Öffnet den Kreis, bricht aber die
  Release-Disziplin: Ein ausgeliefertes Paket ohne zugehörigen `master`-Commit ist später nicht
  nachvollziehbar.

## Konsequenzen

- **Positiv:** Die Kreuzprobe bleibt vor dem Merge verbindlich. Ein Bruch am Skeleton erreicht das
  veröffentlichte Paket nicht.
- **Positiv:** Die Pflichtliste bleibt bei acht Contexts, `bypass_actors` bleibt leer. Der Schutz
  ist nicht dauerhaft gelockert, um einen seltenen Fall zu bedienen.
- **Negativ / in Kauf genommen:** Die Blockade kann wiederkommen, und dann steht das Repository
  still, bis jemand den Notausgang geht. Der Notausgang ist ein Eingriff in eine Schutzregel und
  verlangt eine ausdrückliche Freigabe — er ist kein Automatismus.
- **Negativ / in Kauf genommen:** Seit der Merge Queue (ADR 0001) ist die Lage enger. Die Queue
  fährt die acht Checks auf dem Merge-Kandidaten noch einmal, `Bezugsweg` eingeschlossen; ein
  grünes Häkchen von vor dem Bruch trägt nicht mehr über den Merge. Der Notausgang ist damit nicht
  mehr der bequemste, sondern der einzige Weg.
- **Offen, bewusst nicht hier entschieden:** Ob die Blockade sich **technisch** auflösen lässt,
  indem der Job seine beiden Hälften trennt — ein roter Skeleton-Befund blockierend, ein
  unauflösbares veröffentlichtes Paket als eigener, lauter, aber nicht blockierender Ausgang. Das
  wäre eine Änderung am Gate und gehört in einen eigenen Task, nicht in diese Entscheidung.
