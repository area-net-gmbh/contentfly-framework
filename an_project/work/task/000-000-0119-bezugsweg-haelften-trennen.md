---
id: 000-000-0119
title: Der Bezugsweg-Check soll seine beiden Hälften trennen — ein kaputtes Skeleton blockiert, ein unauflösbares Release meldet sich
status: todo
depends_on: [000-000-0117]
---

# Der Bezugsweg-Check soll seine beiden Hälften trennen — ein kaputtes Skeleton blockiert, ein unauflösbares Release meldet sich

## Context

**Aus `000-000-0117` übrig geblieben, und dort bewusst nicht gelöst.** Jener Task hat entschieden,
dass `check: Bezugsweg von aussen` Pflicht-Check eines Pull Requests **bleibt** (ADR 0002), weil er
eine **Kreuzprobe** ist: Das Paket `areanet/contentfly` kommt vom veröffentlichten Artefakt, das
Projekt, in das es installiert wird, kommt dagegen aus dem Checkout
(`tools/ci/bezugsweg-pruefen.sh`, Zeile 74: `.htaccess bin custom data index.php plugins
favicon.ico robots.txt`). Die zweite Hälfte prüft **kein anderer Check** — die Suite läuft gegen
das `path`-Repository im Baum.

**Der Preis dieser Entscheidung steht in ADR 0002 als offen.** Weil beide Hälften in **einem**
roten Ergebnis zusammenfallen, blockiert ein unauflösbares veröffentlichtes Paket jeden Pull
Request — auch den, der es repariert. Am 2026-12-09 war dieses Repository deshalb für keinen
Pull Request merge-fähig (Läufe `48252819853` und `48261209834`). Der Ausweg ist aufgeschrieben
(`an_project/docs/git.md`, *Der Notausgang — und er hat ein Ende*) und einmal gegangen, aber er ist
ein **Eingriff in eine Schutzregel** und braucht jedes Mal eine ausdrückliche Freigabe.

**Seit dem 2026-12-17 ist die Lage enger, nicht weiter.** Die Merge Queue (ADR 0001) fährt die acht
Checks auf dem Merge-Kandidaten noch einmal. Ein grünes Häkchen von vor dem Bruch trägt nicht mehr
über den Merge; der Notausgang ist damit nicht mehr der bequemste, sondern der einzige Weg.

### Die Idee, die geprüft werden soll

Der Job unterscheidet zwei Fehlerbilder, statt sie in einem roten Haken zu verschmelzen:

| Befund | Was er bedeutet | Soll blockieren? |
|---|---|---|
| Das **Skeleton** passt nicht zum Paket (Installation läuft, Anwendung antwortet nicht wie erwartet) | ein echter Defekt **dieser** Änderung | **ja** |
| Das **veröffentlichte Paket ist gar nicht auflösbar** (`composer install` endet mit *„Your requirements could not be resolved…"*) | eine Aussage über das letzte Release, die kein Pull Request ändern kann | **nein** — aber laut |

**Zu klären ist, ob die Unterscheidung überhaupt verlässlich zu treffen ist.** Composer meldet
beides über denselben Austrittscode; die Unterscheidung müsste an der Meldung oder an einem
vorgelagerten Auflösungsschritt hängen (`composer update --dry-run` gegen die veröffentlichte
Constraint, bevor das Skeleton überhaupt kopiert wird). Eine Heuristik auf Meldungstexten ist
fragil — wenn sie kippt, blockiert sie entweder nichts mehr oder wieder alles. **Dieser Punkt
entscheidet den Task**, nicht die Umsetzung drumherum.

### Was ausdrücklich nicht gemeint ist

**Nicht gemeint ist `continue-on-error`.** Das versteckt einen wahren Befund und widerspricht dem,
was dieses Projekt über Gates aufgeschrieben hat (`000-000-0112`: ein Gate, dessen rotes Ergebnis
niemanden erreicht, ist ein Logbuch, kein Gate). Der nicht-blockierende Ausgang muss **lauter**
sein als heute, nicht leiser — der Meldeweg aus `000-000-0112`
(`tools/ci/zeitplan-melden.sh`, Markierung `zeitplan-rot`) ist dafür schon da.

## Acceptance criteria

- [ ] **Entschieden, ob die Unterscheidung verlässlich machbar ist** — an einem echten Lauf gezeigt,
      nicht am Quelltext behauptet. Ist sie es nicht, ist *das* das Ergebnis des Tasks: Dann wird
      begründet, warum es bei einem Haken bleibt, und der Task schliesst mit dieser Begründung
      statt mit Code.
- [ ] **Der blockierende Teil deckt weiterhin die Skeleton-Hälfte ab.** Belegt an einer absichtlich
      kaputten Skeleton-Änderung (in einem Wegwerf-Branch, nicht auf `master`): Der Check wird rot
      und der Pull Request ist nicht mergebar. Ohne diesen Beleg ist die Deckung aus ADR 0002
      aufgegeben statt umgebaut.
- [ ] **Der nicht-blockierende Teil erreicht einen Menschen** — über den Meldeweg aus
      `000-000-0112` oder einen gleichwertigen, der einen **Zustand** hat (offen = noch kaputt).
      Eine Zeile im Lauf-Log genügt nicht.
- [ ] **Kein `continue-on-error` am Job**, und keine Heuristik, die bei einer geänderten
      Composer-Meldung still auf „alles grün" fällt. Was die Unterscheidung trägt, ist benannt und
      hat einen Test.
- [ ] **ADR 0002 ist fortgeschrieben**, nicht ergänzt: Der Punkt *„Offen, bewusst nicht hier
      entschieden"* wird durch das Ergebnis ersetzt. Wird die Entscheidung aus ADR 0002 dadurch
      abgelöst, entsteht ein neuer ADR und der alte bekommt `superseded by ADR NNNN`.
- [ ] **Der Notausgang in `git.md` ist nachgezogen** — entweder ist er überflüssig geworden und
      wird als solcher gekennzeichnet (nicht gelöscht: der Vorfall vom 09.12. bleibt Beleg), oder
      er gilt weiter und sagt, für welchen Rest-Fall.
- [ ] **`000-000-0117` ist nicht verdoppelt.** Dort steht die Entscheidung und der Ausweg; hier geht
      es ausschliesslich um die technische Trennung der beiden Hälften.

## Verification

```sh
# Der Job und das Skript
grep -n "bezugsweg" .github/workflows/pipeline.yml
sh -n tools/ci/bezugsweg-pruefen.sh

# Die Pflichtliste muss unverändert acht Contexts tragen
gh api repos/area-net-gmbh/contentfly-framework/rulesets/23648309 \
  --jq '[.rules[] | select(.type=="required_status_checks")
         | .parameters.required_status_checks[].context] | length'

# Der Wächter über stille Schritte
vendor/bin/phpunit --filter CiStepsTest
```

Die Blockade wird **nicht nachgestellt** — das hiesse, das veröffentlichte Paket erneut
unbrauchbar zu machen. Die Belegläufe `48252819853` und `48261209834` aus `000-000-0117` stehen.

## Was dieser Task nicht anfasst

- **Die Entscheidung aus ADR 0002** — dass der Check Pflicht-Check bleibt. Dieser Task will ihren
  Preis senken, nicht sie zurücknehmen.
- **Den Notausgang als Verfahren** (`000-000-0117`). Er wird höchstens nachgezogen, nicht ersetzt.
- **Den Meldeweg selbst** (`000-000-0112`). Er wird benutzt, nicht umgebaut.
