---
id: 000-000-0112
title: Veraltete Check-Ergebnisse dürfen keinen Merge freigeben — und sechs rote Zeitplan-Läufe dürfen nicht unbemerkt bleiben
status: done
depends_on: []
---

# Veraltete Check-Ergebnisse dürfen keinen Merge freigeben — und sechs rote Zeitplan-Läufe dürfen nicht unbemerkt bleiben

## Context
**Das Gate hat funktioniert. Gemerkt hat es niemand, und gemergt wurde trotzdem.**

Angelegt mit `000-000-0111` unter der Annahme, `check: composer audit` cache die
Advisory-Datenbank. **Die Annahme war falsch**, und die Messung hat etwas Schlimmeres ergeben.
Die Zeitachse, erhoben am 2026-11-11 aus den Läufen selbst:

| Datum | Ereignis | Beleg |
|---|---|---|
| **2026-11-02 11:56** | PR #120 (Dependabot, `phpdotenv`) wird angelegt. Die Checks laufen **einmal** und sind grün | Lauf `41440694998` auf `b25df645` |
| **2026-11-04** | Die zehn `symfony/*`-Advisories kommen in die Datenbank | `Reported at` der Einträge |
| **2026-11-04 06:00** | Geplanter Lauf auf `master`: **grün** | `41839698235` |
| **2026-11-05 06:00** | Geplanter Lauf auf `master`: **rot**, `check: composer audit` | `42039191270` |
| 06.–10.11. je 06:00 | Geplanter Lauf: **rot**, jeden Tag, immer dasselbe Gate | `42226506586`, `42371610690`, `42480935670`, `42638932052`, `42830526185` |
| **2026-11-06 13:35** | **PR #120 wird gemergt** — auf den Check-Ergebnissen vom **2026-11-02** | `mergedAt` vs. Lauf oben |

**Zwei getrennte Defekte, und keiner davon ist der Lock.**

### 1. Ein erforderlicher Sicherheits-Check kann einen Merge mit vier Tage alten Ergebnissen freigeben
`an_project/docs/git.md` hält fest, dass *„Require branches to be up to date"* **aus** steht, mit
dieser Begründung:

> „sonst müsste jeder Branch vor dem Merge neu auf `master` gesetzt werden, auch wenn sich nichts
> überschneidet. **Die Checks laufen ohnehin gegen den Merge-Stand.**"

**Für `check: composer audit` trägt diese Begründung nicht.** Sie gilt für die sieben Checks, die
ausschliesslich den Baum prüfen — dort ist das Ergebnis eine Funktion des Codes, und *wann* es
erhoben wurde, ist gleichgültig. `composer audit` prüft den Lock gegen eine **veränderliche
äussere Quelle**. Sein Ergebnis ist eine Funktion aus Code **und Zeitpunkt**. Ein grünes Häkchen
vom 02.11. sagt über den 06.11. nichts, und GitHub hat es trotzdem als Freigabe akzeptiert.

Das ist keine theoretische Lücke: Genau so ist `master` am 06.11. mit zehn offenen Advisories
gemergt worden.

### 2. Sechs rote Zeitplan-Läufe in Folge haben zu nichts geführt
Der Zeitplan-Lauf ist das Ergebnis von `000-000-0055` (`cron: '0 6 * * *'`), und er hat **genau
getan, wofür er gebaut wurde** — die Lücke am Tag nach ihrer Veröffentlichung gemeldet. Dann hat
er sie fünf weitere Tage gemeldet. Gefunden wurde sie am 11.11. von Hand, bei der Vorbereitung
eines Releases, das mit der Sache nichts zu tun hatte.

**Ein Gate, dessen rotes Ergebnis niemanden erreicht, ist ein Logbuch, kein Gate.** `000-000-0055`
hat den Lauf geschaffen und damit das aktive Prüfen; der Meldeweg aus einem *fehlgeschlagenen
Zeitplan-Lauf* heraus ist offenbar nicht wirksam. Das ist hier zu schliessen, nicht dort erneut
aufzumachen.

## Nachtrag vom 2026-12-09 — es ist zum zweiten Mal eingetreten, und es gibt eine zweite Blindstelle

**Punkt 2 dieses Tasks hat sich wiederholt.** Vier rote Zeitplan-Läufe in Folge (05.–08.12.,
`47533606559`, `47664131804`, `47886486904`, `48119224404`) wegen acht `phpmailer`-Advisories vom
04.12.; der vom 04.12. war noch grün. Aufgegriffen wurde es am 09.12. **durch eine Meldung von
Hand**, nicht durch den Meldeweg. Beim Befund vom 26.11. war es ein unbeteiligter Pull Request,
diesmal ein Mensch — der Befund dieses Tasks steht damit zum zweiten Mal, ohne dass sich an der
Ursache etwas geändert hat. Behoben wird die Meldung hier, nicht dort: `000-000-0115` hat nur den
Lock gehoben.

**Neu, und hier nachzutragen, weil es die Erhebung dieses Tasks betrifft:** Nicht nur der
*Meldeweg* hat eine Lücke, sondern auch der *Erhebungsumfang*. `check: Bezugsweg von aussen`
läuft im Zeitplan **gar nicht** — `pipeline.yml:213` trägt
`if: github.event_name != 'schedule'`, mit der Begründung „dort geht es nur um den Lock". Folge:
Dass das **veröffentlichte** Paket seit dem 04.12. nicht mehr installierbar ist, hat kein einziger
der vier Zeitplan-Läufe gezeigt. Sichtbar wurde es erst am 09.12. an PR #134, dem ersten
Nicht-Zeitplan-Lauf seit dem 04.12. (der letzte PR davor war #133 von Dependabot, den dasselbe
`if` überspringt, und davor #132 am 27.11.).

**Fünf Tage lang hat die Überwachung gemeldet, der Lock sei verwundbar — und nicht gemeldet, dass
das Produkt nicht mehr auslieferbar ist.** Das ist derselbe Mangel wie Punkt 2, eine Ebene tiefer:
Ein Lauf, der die Hälfte der Checks überspringt, ist ein Gate über die halbe Aussage.

**Die Zirkularität, die daraus folgt, gehört NICHT hierher**, sondern in `000-000-0117`: dass
dieser Check erforderlich ist, am veröffentlichten Artefakt hängt und damit den Merge genau jener
Änderung blockiert, die ihn reparieren würde. Hier bleibt die Frage, **was** ein Zeitplan-Lauf
erhebt und **wen** sein rotes Ergebnis erreicht.

## Acceptance criteria
- [x] **Der Zeitplan-Lauf meldet sich.** Ein fehlgeschlagener geplanter Lauf erzeugt eine Benachrichtigung, die tatsächlich ankommt — nachgewiesen an einem absichtlich rot gemachten Lauf, nicht an der Konfiguration.
- [x] **Frische Ergebnisse für das Audit-Gate.** `check: composer audit` kann einen Merge nicht mehr mit veralteten Ergebnissen freigeben. Entweder läuft das Gate unmittelbar vor dem Merge erneut, oder sein Ergebnis bekommt eine Höchstdauer, oder *„Require branches to be up to date"* wird eingeschaltet — die Wahl ist zu begründen, nicht nur zu treffen.
- [x] Falls *„Require branches to be up to date"* eingeschaltet wird: Die Begründung in `an_project/docs/git.md` wird ersetzt, nicht ergänzt — der Satz „Die Checks laufen ohnehin gegen den Merge-Stand" ist für dieses eine Gate widerlegt und darf nicht stehenbleiben.
- [x] `an_project/docs/git.md` und `deployment.md` halten den Unterschied fest: sieben Checks prüfen den Baum, einer prüft den Baum **gegen eine veränderliche äussere Quelle**. Nur beim letzten verfällt ein grünes Ergebnis.
- [x] **Gegenprobe:** Ein PR, dessen Checks vor einem neu aufgenommenen Advisory grün gelaufen sind, lässt sich **nicht** mergen. Ohne diese Probe ist nicht gezeigt, dass die Lücke geschlossen ist.
- [x] **Entschieden, was ein Zeitplan-Lauf erhebt** (Nachtrag vom 09.12.): Die Begründung „dort geht es nur um den Lock" für `if: github.event_name != 'schedule'` hat fünf Tage lang verdeckt, dass das veröffentlichte Paket nicht installierbar war. Entweder läuft `check: Bezugsweg von aussen` im Zeitplan mit, oder die Begründung wird **ersetzt** und nennt ausdrücklich, was ein Zeitplan-Lauf nicht abdeckt — nicht ergänzt. Die Wahl ist zu begründen; die Abgrenzung zur Pflichtlisten-Frage liegt in `000-000-0117`.
- [x] Geprüft und festgehalten, ob Dependabot für die zehn Advisories einen Security-PR geöffnet hat — und wenn nein, warum nicht. Der passive Weg aus `000-000-0055` hätte hier der zweite Netz sein sollen.

## Verification
```sh
gh run list --event schedule --limit 10 \
  --json databaseId,headSha,conclusion,createdAt   # die Reihe der roten Läufe
gh pr view <nr> --json createdAt,mergedAt,statusCheckRollup
                                                   # Alter der Ergebnisse gegen mergedAt
```
Die Zeitachse oben ist mit genau diesen beiden Aufrufen erhoben und in jeder Zeile mit der
Lauf-ID belegt. Wer sie nachprüft, braucht nichts zu glauben.

## Was dieser Task NICHT ist
Kein Lock-Bump — die zehn Advisories sind mit `000-000-0111` geschlossen und `master` ist mit
dessen Merge wieder grün. Hier geht es ausschliesslich darum, dass der **nächste** Fall vor dem
Merge auffällt statt fünf Tage später bei einer unverwandten Arbeit.

## Zwischenstand (2026-12-17) — vier von sieben, und drei hängen an einer Freigabe

**Vier Kriterien sind eingelöst, drei nicht — und die drei hängen alle an derselben Sache:**
einer Änderung am Ruleset `master-schutz`, die nach dem Protokoll aus `000-000-0117` nicht ohne
ausdrückliche Freigabe vorgenommen wird.

### Was gebaut ist

**Der Meldeweg (`tools/ci/zeitplan-melden.sh`, Job `melden` in `pipeline.yml`).** Ein roter
Zeitplan-Lauf öffnet **ein** Issue mit der Markierung `zeitplan-rot`; jeder weitere rote Lauf
hängt einen Kommentar an statt ein zweites Issue zu öffnen; ein grüner Lauf kommentiert und
**schliesst** es. Als Issue und nicht als E-Mail, weil es kein Secret braucht, für das Team
sichtbar ist und einen Zustand hat — offen heisst „noch rot". `workflow_dispatch` löst den Job
absichtlich mit aus: Ein Meldeweg, der zum ersten Mal im Ernstfall läuft, ist keiner.

**`check: Bezugsweg von aussen` läuft im Zeitplan mit** (Kriterium 6). Die Begründung „dort geht
es nur um den Lock" ist in `pipeline.yml` **ersetzt**, nicht ergänzt, und nennt den Preis: rund
70 Sekunden statt 15, plus Datenbank — gemessen an fünf Tagen Blindflug klein. Die
Pflichtlisten-Frage bleibt ausdrücklich in `000-000-0117`.

**Die Unterscheidung ist dokumentiert** (Kriterium 4), und zwar genauer als der Task sie
ansetzte: Es sind **fünf gegen drei**, nicht sieben gegen einen. `check: Lock-Format` (seit
`000-000-0106`) und `check: Bezugsweg von aussen` hängen ebenso an einer äusseren Quelle wie
`check: composer audit`. Steht in `git.md` (*Frische Ergebnisse*) und `deployment.md`.

**Der Satz ist ersetzt** (Kriterium 3) — und mit einem Befund, der ihn nicht nur abschwächt:
*„Require branches to be up to date" hätte am Vorfall nichts geändert.* Zwischen dem 2026-11-01
und dem Merge von PR #120 hat `master` **keinen einzigen Commit** bekommen; der einzige Eintrag
im Fenster ist #120s eigener Merge-Commit `8ed4a1f9`. Der Branch war durchgehend „up to date",
der Schalter hätte keinen neuen Lauf erzwungen, das Häkchen vom 02.11. hätte gezählt. Damit ist
die im Task als dritte Möglichkeit angebotene Option **empirisch widerlegt**, nicht nur
abgewogen.

**Kriterium 7 ist beantwortet, und die Antwort ist härter als die Frage.** Dependabot hat für
dieses Repository **noch nie** einen Alert erhoben — null in *allen* Zuständen (`open`, `fixed`,
`dismissed`, `auto_dismissed`). Es ist nichts falsch eingestellt: `vulnerability-alerts` aktiv
(HTTP 204), `dependabot_security_updates` `enabled`, `automated-security-fixes`
`{"enabled":true,"paused":false}`, Dependency Graph mit 106 Paketen und 43 `symfony/*` auf
konkreter Lock-Version. **Die Ursache sind zwei Datenbanken:** `composer audit` liest Packagist,
Dependabot liest GHSA. Vier CVEs aus zwei Runden geprüft (`CVE-2026-133753`, `CVE-2026-134790`,
`CVE-2026-149603`, `CVE-2026-149632`) — **keines in GHSA**; Gegenprobe mit `CVE-2020-5275`,
`CVE-2024-50342`, `CVE-2017-16652` liefert jeweils ein `reviewed` GHSA, die Abfrage stimmt also.
Jüngster GHSA-Eintrag zu `symfony/http-foundation`: **2026-10-27**. **Der passive Weg aus
`000-000-0055` konnte für keine der drei Runden greifen** — `composer audit` ist nicht die
schnellere Quelle, sondern die einzige. Das erhöht den Einsatz der Kriterien 1 und 2
erheblich.

**Nebenbei zwei sachliche Fehler berichtigt**, beide an Stellen, die dieser Task ohnehin anfasst:
`deployment.md` führte `check-lock-format` gar nicht in der Job-Tabelle und sprach von „alle
sechs Jobs dieser Tabelle sind erforderliche Checks" (es sind acht Checks aus sieben prüfenden
Jobs); der Kommentar in `pipeline.yml` sprach von „den fuenf anderen Jobs", die die
schedule-Bedingung tragen (es waren vier, seit `check-lock-format` mitläuft).

**Entschieden und als ADR festgehalten:** `an_project/docs/adr/0001-frische-ergebnisse-fuer-aeussere-gates.md`,
dazu der neu angelegte ADR-Index in `architecture.md`.

### Was offen ist, und warum

| Kriterium | Stand | Warum offen |
|---|---|---|
| **1 — Meldung kommt an** | Mechanik gebaut, grüner Pfad **lokal belegt** (Vorfallsuche läuft gegen das echte Repository, Eingabeprüfung greift) | Der Nachweis verlangt einen **absichtlich rot gemachten Lauf**. Der erzeugt ein echtes Issue im öffentlichen Repository — das ist der Nachweis, aber auch eine sichtbare Handlung nach aussen |
| **2 — Frische Ergebnisse** | **entschieden** (ADR 0001: Merge Queue), **nicht geschaltet** | Braucht die Regel `merge_queue` im Ruleset `master-schutz` und die Repository-Einstellung. Eingriff in eine Schutzregel → Freigabe, Vorher-Zustand protokollieren |
| **5 — Gegenprobe** | nicht möglich | Setzt Kriterium 2 voraus. **Und die wörtliche Fassung ist nicht herstellbar:** ein *neu veröffentlichtes* Advisory lässt sich nicht bestellen. Belegbar ist der **Mechanismus** — dass `check: composer audit` auf dem Merge-Kandidaten erneut läuft und der Merge ohne diesen Lauf nicht möglich ist. Das wird so belegt und nicht als das andere ausgegeben |

**Der Status bleibt `in-progress`, nicht `review`.** Drei offene Kriterien sind kein
Abschluss, und ein Task, der mit halber Zusicherung geschlossen wird, ist genau der Fehler,
gegen den dieser Task geschrieben ist.


## Nachtrag (2026-12-17) — Kriterium 1 ist belegt, und der Guard hat einen echten Fehler gefunden

**Der Nachweis liegt an zwei echten Läufen vor, nicht an der Konfiguration.** Ein Zeitplan-Lauf
lässt sich nicht von Hand auslösen und `workflow_dispatch` wirkt erst vom Default-Branch —
deshalb lief der Nachweis über einen **Wegwerf-Branch mit Draft-PR #140**, in dem `melden` auch
im `pull_request` läuft und `ERGEBNIS` festgenagelt ist. Der Branch ist gelöscht, der PR
geschlossen, **nichts davon ist gemergt**.

| Lauf | Pfad | Ergebnis |
|---|---|---|
| `50002543604` | rot | Job `melden` **grün**, Issue **#141 angelegt** |
| `50003556633` | grün | Job `melden` **grün**, Issue **#141 kommentiert und geschlossen** (07:46:42Z) |

Damit sind **beide Richtungen** belegt: Die Meldung entsteht, und sie räumt sich selbst weg.

### Der Guard hat etwas gefunden, das ich übersehen hatte

Derselbe Lauf war an den drei `test:`-Jobs rot — **1218 Tests, 1 Failure**:
`Tests\Unit\Ci\CiStepsTest::testNoStepStaysSilentBypassingTheFunction`. **Die Ursache war
nicht die Probe, sondern das neue Skript**, und der Befund hätte den Task-Branch genauso
getroffen: `tools/ci/zeitplan-melden.sh` unterdrückte an drei Stellen Ausgabe, ohne durch
`tools/ci/schritt.sh` zu laufen — genau der Befund aus `000-000-0029` („im Fehlerfall stirbt
der Schritt lautlos").

**Behoben, und zwei der drei Stellen brauchten die Unterdrückung gar nicht:**

- `gh issue close … --comment "" >/dev/null 2>&1 || gh issue close …` — der Fallback war
  überflüssig. Jetzt ein einziger Aufruf ohne Umleitung.
- `gh label create … >/dev/null 2>&1 || true` — **ersetzt durch eine Abfrage vorher**. Der
  Einzeiler verschluckte nicht nur das erwartete „already exists", sondern jeden anderen Grund,
  etwa eine fehlende Berechtigung; dann wäre erst `gh issue create` umgefallen und die Meldung
  hätte auf die falsche Stelle gezeigt. Derselbe Befund eine Ebene kleiner.
- `command -v gh >/dev/null 2>&1` — bleibt, als **begründete Ausnahme** in `CiStepsTest`. Es ist
  eine Abfrage, kein Arbeitsschritt: Der Fehlschlag *ist* das Ergebnis und wird in derselben
  Anweisung mit eigener Meldung behandelt. Dieselbe Gestalt wie die Composer-Abfrage in
  `audit.sh`, und die Ausnahmeliste prüft sich selbst (`testEveryExceptionIsStillNeeded`).

**Gemessen danach:** `CiStepsTest` **OK (4 Tests, 12 Assertions)**, Unit-Suite
**OK (507 Tests, 1659 Assertions)** — identisch mit dem bekannten Stand —, `actionlint`
**Exit 0, null Befunde**. Die Integrationssuite ist von den geänderten Dateien nicht erreichbar;
verbindlich wird sie im PR-Lauf.

**Dazu der `merge_group`-Auslöser** (Commit `ceda5846`), die Code-Hälfte von ADR 0001. Die
Reihenfolge ist Teil der Änderung und nicht beliebig: Der Auslöser muss **auf `master` liegen,
bevor** die Regel `merge_queue` im Ruleset gesetzt wird — andersherum landet jeder Pull Request
in einer Warteschlange, deren erforderliche Checks nie berichten, auch der, der den Auslöser
nachliefern würde.

**Es bleiben zwei Kriterien offen (2 und 5), beide hinter dem Merge dieses Pull Requests.**

## Nachtrag (2026-12-17, 09:02) — die Queue ist scharf, Kriterium 2 ist eingelöst

**Abgehakt: 6 · offen: 1.** PR #142 ist als `1ce8317d` gemergt, damit liegt der
`merge_group`-Auslöser auf `master` — die Vorbedingung, ohne die das Schalten der Queue das
Repository blockiert hätte. Erst danach ist die Regel gesetzt worden.

**Vor dem Schalten geprüft, nicht angenommen** — drei Dinge am Stand von `master`:

| Prüfung | Ergebnis |
|---|---|
| `merge_group` im `on:`-Block | `['push', 'pull_request', 'merge_group', 'workflow_dispatch', 'schedule']` |
| Berichten alle acht Pflicht-Checks auf `merge_group`? | **ja** — die `if`-Bedingungen schliessen nur `schedule` und Dependabot aus |
| `concurrency`-Gruppe, die einen Kandidaten-Lauf abbrechen könnte | **keine**, und `merge_group` trägt keine Pfadfilter |

Die zweite Zeile ist die wichtige. Ein erforderlicher Check, der auf dem Merge-Kandidaten nie
berichtet, hält die Queue nicht kurz auf, sondern für immer — und das wäre nicht an der Regel
aufgefallen, sondern am ersten Merge danach.

**Geschaltet** am Ruleset `master-schutz` (Id `23648309`), nach dem Protokoll aus `000-000-0117`
mit festgehaltenem Vorher-Zustand:

| | Vorher | Nachher |
|---|---|---|
| Regeln | `deletion`, `non_fast_forward`, `pull_request`, `required_status_checks` | dieselben **plus `merge_queue`** |
| Pflicht-Checks | 8 | 8 — Liste identisch |
| `enforcement` | `active` | `active` |
| *Bypass list* | leer | leer |
| Bedingung | `~DEFAULT_BRANCH` | `~DEFAULT_BRANCH` |
| `strict_required_status_checks_policy` | `false` | `false` |

Genau eine Regel dazugekommen, keine weggefallen — geprüft am Vorher/Nachher-Vergleich der
API-Antwort, nicht an der Oberfläche. Parameter: `merge_method: MERGE` (passend zur
Merge-Methode aus `000-000-0051`), `grouping_strategy: ALLGREEN`,
`check_response_timeout_minutes: 60`, `min_entries_to_merge: 1`, `max_entries_to_build: 5`.

**Wirksamkeit nachgewiesen, nicht nur gesetzt:** `GET /repos/.../rules/branches/master` führt
`merge_queue` unter den wirksamen Regeln von `master` — der Unterschied zu „steht im Ruleset" ist
derselbe, den die Korrektur vom 2026-09-18 in `git.md` teuer gelernt hat (Regel vorhanden, im
privaten Repository aber nicht durchgesetzt).

### Kriterium 5 — was belegt ist und was dieser Pull Request selbst belegen wird

**Die wörtliche Fassung ist nicht herstellbar.** Sie verlangt einen PR, dessen Checks *vor einem
neu aufgenommenen Advisory* grün liefen — ein Advisory lässt sich nicht bestellen. Das wird hier
ausgewiesen und nicht als das andere ausgegeben.

**Strukturell belegt:** Die Regel ist wirksam, und ein Merge ohne Lauf auf dem Kandidaten ist
damit nicht mehr möglich — `pull_request` plus `merge_queue` plus acht Pflicht-Checks lassen
keinen anderen Weg auf `master`.

**Am Verhalten belegt wird es durch diesen Pull Request selbst.** Er ist der erste nach dem
Schalten und muss durch die Queue; sein `merge_group`-Lauf ist die Messung. Was dort zu sehen
sein muss: ein Lauf auf einem Kandidaten-Ref `gh-readonly-queue/master/...`, darin die acht
erforderlichen Checks, und `melden: Zeitplan-Lauf` **übersprungen** (seine Bedingung nennt nur
`schedule` und `workflow_dispatch`). Das Ergebnis wird nach dem Merge nachgetragen; erst dann
ist Kriterium 5 abgehakt und der Task `done`.

**Warum ein zweiter Branch für denselben Task.** Die Regel ist ein Branch und ein Commit je Task.
Hier ging es nicht in einem: Das Schalten der Queue setzt voraus, dass der Auslöser schon auf
`master` liegt, und der kam erst mit dem Merge von PR #142 dorthin. Die Abhängigkeit steckt in
der Sache, nicht in der Arbeitsweise.

## Abschluss (2026-12-17, 09:30) — Kriterium 5 ist am Verhalten belegt, sieben von sieben

PR #143 ist **durch die Queue** gemergt, und damit ist die Messung gemacht, die im Nachtrag
vorher angekündigt war. Vorhergesagt waren drei Dinge, eingetroffen sind drei:

| Vorhergesagt | Gemessen |
|---|---|
| ein Lauf auf einem Kandidaten-Ref `gh-readonly-queue/master/...` | Lauf `50009950135`, `event: merge_group`, Branch `gh-readonly-queue/master/pr-143-1ce8317d…` |
| darin die acht erforderlichen Checks | alle acht `success` |
| `melden: Zeitplan-Lauf` übersprungen | `skipped` |

**Der Beleg, der zählt, ist der Merge-Commit.** Der Kandidaten-Ref zeigte auf
`04d76027e0a39523a4a20c8eb3919076847a75e3`, und genau dieser Commit ist jetzt die Spitze von
`master`. Gemergt wurde also **der Kandidat, nicht der Branch** — der Stand, auf dem die acht
Checks gelaufen sind, ist bitgenau der Stand, der auf `master` liegt. Zwischen Messung und Merge
ist kein Spalt mehr, in den ein Advisory passt.

**Dauer:** 08:25:45 → 08:30:37 UTC, **4m52s** Kandidaten-Lauf, Merge um 08:30:50. Die in ADR 0001
angesetzten „rund vier Minuten" sind damit nachgemessen und leicht nach oben zu korrigieren;
die Grössenordnung stimmt.

**Was damit erledigt ist:** Der Fall vom 2026-11-06 — PR #120 gemergt auf Check-Ergebnissen vom
02.11., vier Tage nachdem zehn `symfony/*`-Advisories bekannt wurden — ist strukturell nicht mehr
möglich. Nicht unwahrscheinlicher: nicht möglich, weil `pull_request`, `merge_queue` und die acht
Pflicht-Checks zusammen keinen anderen Weg auf `master` lassen und `composer audit` die
Advisory-Datenbank im Moment des Mergens liest.

**Die wörtliche Fassung von Kriterium 5 bleibt, was sie war: nicht herstellbar.** Ein PR, dessen
Checks *vor einem neu aufgenommenen Advisory* grün liefen, verlangt ein Advisory auf Bestellung.
Belegt ist der Mechanismus, und zwar vollständig — Regel wirksam, Kandidat gebaut, Checks darauf
gelaufen, Kandidat gemergt. Das Kriterium ist damit eingelöst, soweit es einlösbar ist; wer später
mehr verlangt, verlangt etwas anderes.

**Zwei Dinge bleiben offen und gehören ausdrücklich nicht hierher:**

- `000-000-0117` — die Zirkularität von `check: Bezugsweg von aussen` ist durch die Queue
  **schärfer** geworden, nicht milder: Steht das veröffentlichte Paket auf einem kaputten Stand,
  blockiert die Queue jetzt auch die Änderung, die ihn repariert. Festgehalten in ADR 0001.
- Die Meldung bleibt die zweite Schicht. Die Queue schützt den Merge, nicht die Tage dazwischen —
  solange ein Issue mit der Markierung `zeitplan-rot` offen ist, wird nicht gemergt.
