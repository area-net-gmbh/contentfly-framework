---
id: 000-000-0117
title: Ein Pflicht-Check am veröffentlichten Paket macht seine eigene Reparatur unmergebar — der Weg aus dem Kreis ist aufzuschreiben
status: todo
depends_on: []
---

# Ein Pflicht-Check am veröffentlichten Paket macht seine eigene Reparatur unmergebar — der Weg aus dem Kreis ist aufzuschreiben

## Context

**Am 2026-12-09 war dieses Repository nicht merge-fähig, und zwar für keinen Pull Request.** Nicht
wegen eines Fehlers im Code und nicht wegen einer fehlgeschlagenen Prüfung an einer Änderung,
sondern weil ein **erforderlicher** Check am **veröffentlichten** Paket hängt und dieses Paket aus
sich heraus unbrauchbar geworden war.

Die Kette, gemessen an PR #134:

```
check: Bezugsweg von aussen grün   ←  braucht einen neuen Tag auf contentfly-framework-dist
neuer Tag                          ←  braucht den Fix auf master (000-000-0116 verlangt den Tag dort)
Merge auf master                   ←  braucht alle acht Pflicht-Checks grün, Bezugsweg eingeschlossen
```

**Der Kreis ist geschlossen, und er ist nicht durch Arbeit an einem Branch zu öffnen.** Der Job
installiert nicht den Baum, sondern das, was `contentfly-framework-dist` ausliefert — und das
veröffentlichte `v2.5.1` verlangt `phpmailer/phpmailer: ^6.10`, dessen gesamte Reihe seit dem
2026-12-04 Advisories trägt. Composer ≥ 2.9 lädt solche Fassungen bei der Auflösung nicht
(`policy.advisories.block`, Vorgabe `true`), also endet `composer install` mit *„Your requirements
could not be resolved to an installable set of packages."*

### Die Schutzregel, nachgesehen statt angenommen

`master-schutz` (`000-000-0051`), Ruleset `23648309`, aktiv:

| | |
|---|---|
| `bypass_actors` | **leer** — niemand kann die Regel umgehen |
| Pflicht-Checks | **alle acht**, `check: Bezugsweg von aussen` eingeschlossen |
| `strict_required_status_checks_policy` | `false` (*Require branches to be up to date* aus, wie in `git.md` beschrieben) |

### Zwei Belege, dass die Ursache nicht in der Änderung liegt

- Lauf `48252819853` (09.12., **vor** dem Fix, PR #134 trug nur Markdown): Bezugsweg **rot**.
- Lauf `48261209834` (09.12., **nach** dem Fix aus `000-000-0115`): sieben Checks grün, darunter
  `composer audit` und `test: PHP 8.3/8.4/8.5` — Bezugsweg **unverändert rot**, mit derselben
  Meldung.

**Der Check sagt also die Wahrheit**, und das ist der Punkt: *Das ausgelieferte Produkt ist gerade
kaputt.* Er ist kein falscher Alarm und soll nicht stillgelegt werden. Nur ist er an der Stelle
erforderlich, an der er die Reparatur verhindert.

### Warum das wiederkommt und nicht an phpmailer hängt

Die Lage entsteht jedes Mal, wenn eine Abhängigkeit des **veröffentlichten** Pakets ein Advisory
bekommt, für das es **innerhalb der veröffentlichten Constraint keine Korrektur** gibt. Dann ist
das letzte Release unauflösbar, und das Repository blockiert sich selbst bei dem Versuch, es zu
ersetzen. Bei `000-000-0109`, `0111` und `0113` trat es nicht auf, weil dort `^7.4` die Korrektur
schon zuliess — der Lock wanderte, die veröffentlichte Constraint blieb gültig.

### Der ungelöste Teil ist eine Entscheidung, keine Technik

Drei Wege standen am 09.12. zur Wahl, und die Wahl gehört nicht in einen Lauf, sondern
aufgeschrieben:

1. **Den Bezugsweg vorübergehend aus der Pflichtliste nehmen** (oder einen Bypass-Actor eintragen),
   mergen, ausliefern, Regel zurückstellen. Kleinster umkehrbarer Schritt — aber ohne
   festgehaltenen Anfang und Ende wird daraus eine dauerhaft offene Regel.
2. **Aus dem Branch veröffentlichen**, ohne Merge. Öffnet den Kreis, bricht aber die
   Release-Disziplin: ein ausgeliefertes Paket ohne zugehörigen `master`-Commit ist später nicht
   nachvollziehbar.
3. **Den Job nachgiebig machen.** Widerspricht dem, was dieses Projekt über Gates aufgeschrieben
   hat (`000-000-0112`: „Ein Gate, dessen rotes Ergebnis niemanden erreicht, ist ein Logbuch, kein
   Gate") und versteckt einen wahren Befund.

**Die vierte Möglichkeit ist die eigentliche Frage dieses Tasks:** Gehört ein Check, den **kein
Pull Request beeinflussen kann**, überhaupt in die Pflichtliste eines Pull Requests? Er prüft nicht
die Änderung, sondern den Auslieferungsstand. Als Pflicht-Check **nach** einem Release oder auf
`master` wäre er genauso wirksam und könnte niemanden blockieren, der ihn gerade reparieren will.
Dagegen steht, dass ein Check, der nur nach dem Release läuft, den Fehler erst findet, wenn er
schon ausgeliefert ist. Beides ist zu wiegen, nicht zu behaupten.

## Die Pflichtliste ist geöffnet — Protokoll (2026-12-09)

**Weg 1 aus dem Context ist gegangen, auf ausdrückliche Anweisung.** Dies ist der Beleg, der das
Kriterium „mit festgehaltenem Anfang **und** Ende" einlöst. **Solange dieser Abschnitt kein Ende
nennt, ist `master` schwächer geschützt als vorgesehen.**

### Geöffnet

| | |
|---|---|
| Zeitpunkt | **2026-12-09, 10:11:10 +01:00** (`updated_at` des Rulesets) |
| Ruleset | `23648309` · `master-schutz` · `enforcement: active` |
| Geändert | **genau eine** Zeile: `check: Bezugsweg von aussen` aus `required_status_checks` entfernt — **8 → 7** |
| Unberührt | `bypass_actors` bleibt **leer** · Regeln `deletion`, `non_fast_forward`, `pull_request` unverändert · `strict_required_status_checks_policy: false` · `conditions` (`~DEFAULT_BRANCH`) |
| Wirkung, gemessen | PR #134 ging von `BLOCKED` auf **`MERGEABLE` / `UNSTABLE`** — mergebar, der rote Bezugsweg ist jetzt nicht-erforderlich und bleibt sichtbar |
| Grund | Die Zirkularität aus dem Context: Ohne Merge kein Tag, ohne Tag kein grüner Bezugsweg, ohne grünen Bezugsweg kein Merge. `bypass_actors` ist leer, es gab also keinen anderen Weg |

**Der Stand VOR der Änderung, zum Zurückstellen** — die acht Contexts in der ursprünglichen
Reihenfolge:

```
check: Vorlagen-Konfiguration
check: composer audit
check: PHPStan
check: Bezugsweg von aussen      ← dieser ist entfernt
test: PHP 8.3
test: PHP 8.4
test: PHP 8.5
check: Lock-Format
```

Der vorherige Zustand trug `updated_at: 2026-09-29T13:36:59.037+02:00`. **Diese Liste steht hier,
weil sie sonst nirgends dauerhaft liegt** — die JSON-Sicherung lag im Scratchpad der Sitzung und
ist nicht verlässlich.

### Zurückgestellt

**Zurückgestellt am 2026-12-09 um 11:34:52 +01:00** (`updated_at` des Rulesets `23648309`), nachdem
die Bedingung darunter eingelöst war.

| | |
|---|---|
| Der Lauf, der den Check grün zeigt | **`48280566302`** auf `3d2ae0b1` — **derselbe** Lauf, der ihn vorher rot zeigte, nur erneut gefahren, nachdem `v2.6.0` veröffentlicht war. Keine Zeile Code dazwischen. |
| Gegenprobe der Liste | frisch von der API gelesen: **acht** Contexts in der oben protokollierten Reihenfolge, `bypass_actors` leer, alle vier Regeln (`deletion`, `non_fast_forward`, `pull_request`, `required_status_checks`) unverändert |
| Vor dem Schreiben geprüft | die Ist-Liste deckte sich **programmatisch** mit dem Protokoll — genau ein Context fehlte, und zwar der dokumentierte. Hätte sie abgewichen, wäre nichts geschrieben worden: In der Zwischenzeit kann jemand anders an der Liste gedreht haben. |

**Damit ist nur das Protokoll geschlossen, nicht der Task.** Die inhaltlichen Kriterien unten —
die Zirkularität dort beschreiben, wo die Gates beschrieben sind, die Checks nach ihrer
Abhängigkeit unterscheiden, die Pflicht-Check-Frage entscheiden und den Ausweg reproduzierbar
aufschreiben — sind unberührt. Der Vorfall, an dem sie belegt werden sollen, ist jetzt vollständig:
rot am 2026-12-09, Ausweg gegangen, Release draussen, grün auf demselben Commit.

**Bedingung für das Zurückstellen:** Das Release aus `000-000-0116` ist draussen und
`contentfly-framework-dist` trägt einen Tag, dessen Paket `^7.4` verlangt. Erst dann kann der
Check grün werden; vorher zurückgestellt, entsteht die Blockade erneut.

## Acceptance criteria

- [ ] **Die Zirkularität ist beschrieben**, wo die Gates dieses Projekts beschrieben sind
      (`an_project/docs/git.md`, Abschnitt zu den Pflicht-Checks, und `deployment.md`): dass ein
      Check am eigenen veröffentlichten Artefakt hängt und was daraus folgt.
- [ ] **Die Checks sind nach ihrer Abhängigkeit unterschieden**, nicht nur aufgezählt — drei Arten
      statt der zwei aus `000-000-0112`: solche, die den **Baum** prüfen (Ergebnis hängt nur am
      Code) · solche, die den Baum gegen eine **veränderliche äussere Quelle** prüfen
      (`composer audit`) · und solche, die das **eigene veröffentlichte Artefakt** prüfen
      (`Bezugsweg`). Nur die letzte Art kann eine Änderung blockieren, die sie selbst reparieren
      würde.
- [ ] **Entschieden und begründet, ob `check: Bezugsweg von aussen` ein Pflicht-Check eines Pull
      Requests bleibt** — mit der Gegenrechnung aus dem Context (Blockade jetzt gegen späten Befund
      nach dem Release). Bleibt er es, ist der Ausweg Pflicht (nächster Punkt); wird er verschoben,
      ist zu sagen, welcher Lauf ihn stattdessen trägt und wer sein rotes Ergebnis erfährt.
- [ ] **Der Ausweg ist aufgeschrieben und reproduzierbar**, nicht einmal gegangen: Wer vor derselben
      Blockade steht, findet die Schritte in `an_project/docs/git.md` — was geändert wird, wie es
      belegt wird, und **wann es zurückgestellt ist**. Eine Regeländerung ohne festgehaltenes Ende
      ist eine dauerhaft offene Regel.
- [ ] **An diesem Vorfall belegt, nicht nur vorgesehen:** Der gewählte Weg ist am Release aus
      `000-000-0116` einmal gegangen, mit Lauf-Id und Zeitpunkt von Öffnen und Zurückstellen.
      **Halb eingelöst:** Das Öffnen ist protokolliert (Abschnitt *Die Pflichtliste ist geöffnet*,
      2026-12-09 10:11:10 +01:00); das Zurückstellen fehlt noch und ist die Bedingung, unter der
      dieser Task überhaupt `done` werden kann.
- [x] **Die Pflichtliste trägt wieder acht Contexts**, nachgeprüft an der API und nicht an der
      Erinnerung. **Dieser Punkt ist der eigentliche Abschluss des Tasks** — ein Task, der mit
      geöffneter Schutzregel geschlossen wird, hinterlässt genau den Zustand, gegen den er
      geschrieben ist.
- [ ] **`000-000-0112` ist nicht verdoppelt.** Dort geht es um den Meldeweg und um die Frische
      eines Ergebnisses; hier um die Zirkularität und die Pflichtliste. Die Grenze steht in beiden
      Tasks, und der Bezugsweg-Nachtrag in `0112` verweist hierher.

## Verification

```sh
# Schutzregel: Pflichtliste und Bypass-Liste
gh api repos/area-net-gmbh/contentfly-framework/rulesets/23648309 \
  --jq '{bypass: .bypass_actors, rules: [.rules[] | select(.type=="required_status_checks")
         | .parameters.required_status_checks[].context]}'

# Die Bedingung, die den Job im Zeitplan überspringt
grep -n "github.event_name != 'schedule'" .github/workflows/pipeline.yml
```

Die Blockade selbst ist an den zwei Läufen `48252819853` und `48261209834` belegt; der zweite
zeigt sieben grüne Checks und denselben roten Bezugsweg. Ein neuer Beleg muss nicht erzeugt
werden — **absichtlich kein Nachstellen**, das hiesse, das veröffentlichte Paket erneut
unbrauchbar zu machen.

## Was dieser Task nicht anfasst

- **Das Release selbst** (`000-000-0116`) und die Behebung der Advisories (`000-000-0115`). Dieser
  Task erklärt, warum deren Reihenfolge klemmt, und löst sie nicht an ihrer Stelle.
- **Der Meldeweg roter Zeitplan-Läufe** und die Frische des Audit-Ergebnisses — `000-000-0112`.
