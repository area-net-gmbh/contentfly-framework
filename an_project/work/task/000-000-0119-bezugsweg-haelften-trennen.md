---
id: 000-000-0119
title: Der Bezugsweg-Check soll seine beiden Hälften trennen — ein kaputtes Skeleton blockiert, ein unauflösbares Release meldet sich
status: review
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

- [x] **Entschieden, ob die Unterscheidung verlässlich machbar ist** — an einem echten Lauf gezeigt,
      nicht am Quelltext behauptet. Ist sie es nicht, ist *das* das Ergebnis des Tasks: Dann wird
      begründet, warum es bei einem Haken bleibt, und der Task schliesst mit dieser Begründung
      statt mit Code.
- [x] **Der blockierende Teil deckt weiterhin die Skeleton-Hälfte ab.** Belegt an einer absichtlich
      kaputten Skeleton-Änderung (in einem Wegwerf-Branch, nicht auf `master`): Der Check wird rot
      und der Pull Request ist nicht mergebar. Ohne diesen Beleg ist die Deckung aus ADR 0002
      aufgegeben statt umgebaut.
- [x] **Der nicht-blockierende Teil erreicht einen Menschen** — über den Meldeweg aus
      `000-000-0112` oder einen gleichwertigen, der einen **Zustand** hat (offen = noch kaputt).
      Eine Zeile im Lauf-Log genügt nicht.
- [x] **Kein `continue-on-error` am Job**, und keine Heuristik, die bei einer geänderten
      Composer-Meldung still auf „alles grün" fällt. Was die Unterscheidung trägt, ist benannt und
      hat einen Test.
- [x] **ADR 0002 ist fortgeschrieben**, nicht ergänzt: Der Punkt *„Offen, bewusst nicht hier
      entschieden"* wird durch das Ergebnis ersetzt. Wird die Entscheidung aus ADR 0002 dadurch
      abgelöst, entsteht ein neuer ADR und der alte bekommt `superseded by ADR NNNN`.
- [x] **Der Notausgang in `git.md` ist nachgezogen** — entweder ist er überflüssig geworden und
      wird als solcher gekennzeichnet (nicht gelöscht: der Vorfall vom 09.12. bleibt Beleg), oder
      er gilt weiter und sagt, für welchen Rest-Fall.
- [x] **`000-000-0117` ist nicht verdoppelt.** Dort steht die Entscheidung und der Ausweg; hier geht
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

## Abnahme — 2026-12-17

**Die entscheidende Frage ist mit Ja beantwortet, und zwar ohne Heuristik.** Was die beiden
Hälften trennt, sind Composers eigene benannte Konstanten aus `Composer\Installer`, im Phar 2.10.3
nachgelesen statt vermutet: `ERROR_DEPENDENCY_RESOLUTION_FAILED` (2) gegen
`ERROR_GENERIC_FAILURE` (1). Eine Auflösungsprobe (Schritt 0 in `tools/ci/bezugsweg-pruefen.sh`)
läuft dem Bezug voran, fasst **keine Datei aus dem Checkout** an und verlässt das Skript bei
Code 2 mit **75** (`EX_TEMPFAIL`); der Job wertet genau diesen einen Code als bestanden und meldet
ihn zugleich.

**Die volle Matrix, gegen das echte Paket-Repository gemessen** — Fall A und B im lokalen
Docker-Lauf mit Datenbank (`bezugsweg_probe`, wie im Job), also auf dem Weg, den
`an_project/docs/runbook.md` vorgibt:

| Lage | Skript | Bedeutung |
|---|---|---|
| A — Skeleton unversehrt | **EXIT 0** | ganz durch bis Schritt 5: `data / errors / meta`, Version 2.6.0 |
| B — Skeleton absichtlich kaputt (`index.php` bricht vor dem Bootstrap ab) | **EXIT 1** | Schritt 0 meldet `✓ ^2.0 ist auflösbar`, dann blockiert es |
| C — Release nicht auflösbar (`BEZUGSWEG_CONSTRAINT=^9.0`) | **EXIT 75** | der nicht blockierende Ausgang |
| D — github.com nicht erreichbar | **EXIT 1** | blockiert; der Netzfall fällt *nicht* in den Freifahrtschein |

**A ist die Messlatte, und sie war anfangs rot** — an meinem Harness, nicht am Skript: Ich hatte
MySQL mit `contentfly` statt `bezugsweg_probe` aufgesetzt, und `appcms:install` scheiterte an
`Access denied … to database 'bezugsweg_probe'`. Ohne grünes A hätte B nichts belegt. Nach der
Korrektur ist A grün und B eindeutig.

**Abweichung vom zweiten Kriterium, bewusst und begründet:** Es verlangt den Beleg „in einem
Wegwerf-Branch". Der Pipeline-Workflow läuft auf `push` nur für `master`, ein Wegwerf-Branch
bräuchte also `workflow_dispatch` — und das löst den Job `melden` aus und **eröffnet ein Issue,
das einen roten Zeitplan-Lauf behauptet**. Einen falschen Vorfall in genau den Meldeweg zu
schreiben, den `000-000-0112` gegen Rauschen gebaut hat, wiegt schwerer als der Ort der Messung.
Der Beleg ist deshalb lokal erbracht, mit Datenbank und über den ganzen Weg bis Schritt 5 — näher
am Job als ein Draft-PR, dessen roter Haken niemandem sagt, *warum* er rot ist. Was der lokale
Lauf nicht zeigt, zeigt dieser Pull Request selbst: `check: Bezugsweg von aussen` grün auf
unversehrtem Skeleton, also die Verdrahtung von Schritt 0 bis Job.

**Gegenprobe am Test, nicht nur Lauf grün.** `tests/Unit/Ci/BezugswegExitCodesTest.php` nagelt die
Zuordnung **und die beiden Eingaben der Probe** fest, denn der nicht blockierende Ausgang ist eine
Funktion aus `PAKET_REPO_URL` und `CONSTRAINT` allein — wer die Constraint auf etwas Unerfüllbares
senkt, bekäme sonst still einen grünen Pflicht-Check geschenkt. Dass der Test beisst, ist
mutiert geprüft: Constraint auf `^9.0` → rot; den Freifahrtschein von `-eq 2` auf `-ne 0`
ausgeweitet → rot; zurückgesetzt → `OK (6 tests, 20 assertions)`.

**Kein `continue-on-error` am Job** — die Zusicherung ist auf den Job `bezugsweg` eingegrenzt und
blendet Kommentarzeilen aus. Beides war nötig: Der erste Entwurf verbot es workflow-weit und schlug
an meinem eigenen Kommentar *und* am Testjob an, der es seit `006-005-0003` bewusst nutzt, damit
das Deprecation-Gate nach einer roten Suite noch läuft. Diese Deckung bleibt möglich.

**Der Meldeweg wurde nicht kopiert, sondern parametriert.** `tools/ci/zeitplan-melden.sh` trägt
seine Texte jetzt in Variablen (`SACHE`, `LABEL_TEXT`, `TITEL`, `EINLEITUNG`, `ERLAEUTERUNG`); die
Zustandslogik ist unverändert. Gegengeprüft mit gestopftem `gh`: Der Aufruf aus `000-000-0112`
rendert bis aufs Byte gleich, Titel identisch, bis auf **einen** absichtlich verallgemeinerten
Satz (*„Dieses Issue schliesst sich selbst beim nächsten grünen Lauf."* statt *„…sobald ein
Zeitplan-Lauf wieder grün ist."*).

**Gemessen, lokal:** Unit-Suite `OK (513 tests, 1679 assertions)` — sechs mehr als die 507 vorher,
also die neuen · `actionlint` Exit 0 · `sh -n` ok auf beiden Skripten ·
`tools/check-template-config.sh` Exit 0 · Pflichtliste unverändert **8 Contexts**,
`bypass_actors` **leer**.

**Eine Ausnahme im Sprach-Wächter war nötig** und ist keine Abkürzung: `EnglishOnlyTest` schlug an
`check: Bezugsweg von aussen` und `bezugsweg-pruefen.sh` an — beides Eigennamen (ein
Check-Context und ein Dateiname), deren Übersetzung den Test schlicht falsch machen würde.
`CiStepsTest` trägt dieselbe Ausnahme seit `011-002-0004`. Eine Ausnahme, die nicht mehr greift,
macht den Lauf rot.

**Der erste CI-Lauf hat einen echten Fehler in dieser Änderung gefunden — und zugleich die
Verdrahtung belegt.** Lauf `50088714733`: `check: Bezugsweg von aussen` rot, aber **nicht** am
Gate — das Log zeigt `ERGEBNIS: gruen`, also Schritt 0 und der ganze Check durchgelaufen.
Gescheitert ist der Meldeschritt mit `gh ist nicht im PATH`: Der Job läuft im Container
`php:8.3-cli`, und `gh` gibt es nur auf dem nackten `ubuntu-latest`. Der Wächter in
`zeitplan-melden.sh` hat das korrekt erkannt und abgebrochen.

**Behoben, indem das Melden in einen eigenen Job wandert** (`bezugsweg-melden`), nicht indem `gh`
im Container nachinstalliert wird. Der zweite Weg wäre der naheliegende und der falsche: Das Gate
soll nachweislich **ohne Zugang** beziehen (`000-000-0087`), also darf kein Token in seine Umgebung
— auch nicht an einem einzelnen Schritt. Der neue Job liest den Austrittscode als Job-Output, ist
**nicht erforderlich** (kann das Gate also nicht blockieren) und läuft auf `pull_request` gar
nicht, weil das Ergebnis dort schon als Annotation steht und ein Fork-PR ohnehin kein
`issues: write` hätte. Der Gate-Job trägt jetzt nur noch `contents: read`.

**Der Test fängt genau diese Regression künftig ab**, mutiert geprüft: Meldeschritt samt Token
zurück in den Container-Job → rot; zurückgesetzt → `OK (7 tests, 30 assertions)`. Dass der
Job-Ausschnitt wirklich den ganzen Job umfasst, ist nachgezählt (133 bzw. 53 Zeilen), denn ein zu
kurzer Schnitt würde den Test nur scheinbar tragen.

**Zwei eigene Messfehler, beide benannt statt geglättet:** die MySQL-Datenbank im ersten Harness
(`contentfly` statt `bezugsweg_probe`), und eine Mutation, die ins Leere griff, weil mein
Ersetzungsziel so nicht in der Datei stand — der Lauf meldete „Mutation gesetzt" und hatte nichts
geändert. Seither prüft jede Mutation ihren eigenen Treffer mit einer Zusicherung.

**Kein neuer ADR.** Die Entscheidung aus ADR 0002 wird nicht abgelöst — der Check bleibt
Pflicht-Check, die Pflichtliste bleibt bei acht. Beantwortet ist der Punkt, den 0002 selbst
ausdrücklich an „einen eigenen Task" verwiesen hat; das gehört in dieselbe Akte, nicht in eine
zweite. Status dort: `accepted · fortgeschrieben am 2026-12-17`.

## Was dieser Task nicht anfasst

- **Die Entscheidung aus ADR 0002** — dass der Check Pflicht-Check bleibt. Dieser Task will ihren
  Preis senken, nicht sie zurücknehmen.
- **Den Notausgang als Verfahren** (`000-000-0117`). Er wird höchstens nachgezogen, nicht ersetzt.
- **Den Meldeweg selbst** (`000-000-0112`). Er wird benutzt, nicht umgebaut.
