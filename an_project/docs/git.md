<!-- PURPOSE: Die VERENGUNG der Framework-Git-Konventionen durch dieses Projekt — vor allem die Scopes. Overlay, kein Fork. -->

# Git conventions — overlay

Die Baseline ist `.an_framework/docs/git-conventions.md`. **Nicht hierher kopieren.**
Bei Konflikt gewinnt diese Datei. `/commit` liest zuerst die Baseline, dann diese Datei.

## Scopes

Commit-Scopes sind fachliche Module *dieses* Projekts, keine Dateinamen.

<!-- z. B. authentication · data-model · infrastructure · ci · docs -->

## Branch names

<!-- z. B. feat/<id>-<slug>, aus der Work-Item-ID abgeleitet -->

## Integration branch

**`master` — und er ist geschützt**, seit **2026-09-18**, über das Ruleset `master-schutz`
(`000-000-0051`). Ein direkter Push wird abgelehnt; jede Änderung geht über einen Pull Request.
Gegenprobe am selben Tag: GitHub lehnt einen direkten Push ab mit *„Changes must be made through a
pull request"* und *„6 of 6 required status checks are expected"*.

> **Korrektur.** Bis 2026-09-18 stand hier „geschützt seit 2026-09-17". Das stimmte nicht: Die
> Entscheidungen waren getroffen und aufgeschrieben, geschaltet war nichts — und hätte es nicht
> sein können. Branch-Schutz **und** Rulesets werden in einem **privaten** Repository erst mit
> GitHub Team durchgesetzt. Wirksam wurde die Regel erst, als das Repository öffentlich wurde.
> Wer eine Schutzregel dokumentiert, prüft sie mit einem abgelehnten Push, nicht mit der Doku.

### Was die Regel verlangt

| | |
|---|---|
| Erforderliche Checks | **alle acht** — `check: Vorlagen-Konfiguration`, `check: composer audit`, `check: PHPStan`, `check: Bezugsweg von aussen`, `test: PHP 8.3`, `test: PHP 8.4`, `test: PHP 8.5` (seit `000-000-0096`), `check: Lock-Format` (seit `000-000-0106`, geschaltet 2026-09-29) |
| Freigabe | **keine** — bei dieser Teamgrösse wäre sie ein Hindernis ohne Nutzen, und GitHub lässt niemanden den eigenen Pull Request freigeben |
| Gilt für Administratoren | **ja** — die *Bypass list* des Rulesets ist leer |
| Force-Push und Löschen | **verboten** |
| Merge-Methode | **nur Merge** — Squash und Rebase sind abgeschaltet. Ein Merge-Commit hält einen Task als eine revertierbare Einheit zusammen, und eine Story behält ihre Commits je Task. |
| „Require branches to be up to date" | **aus** — sonst müsste jeder Branch vor dem Merge neu auf `master` gesetzt werden, auch wenn sich nichts überschneidet. Für die fünf Checks, die reine Funktionen des Baums sind, trägt das; für die drei, deren Ergebnis ausserhalb des Baums entsteht, trägt es **nicht**, und dieser Schalter wäre dort auch nicht die Abhilfe — siehe *Frische Ergebnisse* unten. |
| Merge Queue | **an** — seit 2026-12-17, `000-000-0112` / ADR 0001. Gemergt wird nicht der Branch, sondern ein Kandidat aus Branch **und** aktuellem `master`, und die acht Checks laufen darauf noch einmal. Ein grünes Häkchen von gestern reicht damit nicht mehr. |
| Wo eingestellt | *Settings → Rulesets* — **nicht** unter *Branches*; zwei Regelwerke nebeneinander widersprechen sich irgendwann |

**Warum alle sechs und nicht nur die drei schnellen:** Die beiden teuersten Jobs sind genau die,
die in Epic `011` vier Defekte gefunden haben, welche lokal **alle** unsichtbar waren. Sie
wegzulassen hätte den Schutz auf das reduziert, was ohnehin jeder lokal sieht.

**Die Freigabe-Frage bleibt offen, nicht beantwortet für immer.** Sie wird nachgezogen, sobald
mehr als eine Person committet — dann ist sie wirksam statt blockierend.

### Frische Ergebnisse — drei Arten von Checks, nicht zwei

**Festgehalten mit `000-000-0112`, geschärft mit `000-000-0117`.** Die acht erforderlichen Checks
sind nicht gleichartig, und der Unterschied entscheidet zweierlei: wie lange ein grünes Häkchen
etwas wert ist, und ob ein Pull Request sein rotes Ergebnis überhaupt beeinflussen kann.

| Art | Checks | Ergebnis hängt an | Verfällt ein grünes Häkchen? | Kann ein PR es grün machen? |
|---|---|---|---|---|
| **Baum** | `check: Vorlagen-Konfiguration`, `check: PHPStan`, `test: PHP 8.3`, `test: PHP 8.4`, `test: PHP 8.5` | nur dem Code | **nein** — ohne Commit ändert sich nichts | ja |
| **Baum × fremde Quelle** | `check: composer audit` (Advisory-Datenbank), `check: Lock-Format` (Composer-Fassungen) | Code **und** Zeitpunkt | **ja** — ohne jeden Commit | ja — der Lock ist im Baum |
| **Baum × eigenes Artefakt** | `check: Bezugsweg von aussen` (das von diesem Projekt **veröffentlichte** Paket) | Code **und** dem letzten Release | **ja** — ohne jeden Commit | **nur zur Hälfte** |

**`000-000-0112` hat die letzten beiden Arten noch zusammengefasst, und das war zu grob.** Die
dritte Art ist keine Abstufung der zweiten, sondern eine andere Sache: Bei `composer audit` liegt
die Korrektur im Baum — ein Lock-Bump macht den Check grün, der Pull Request löst sein eigenes
Problem. Bei `Bezugsweg` liegt die eine Hälfte ausserhalb des Baums, und zwar in einem Artefakt,
das **dieses Projekt selbst** herausgegeben hat. **Nur diese Art kann eine Änderung blockieren,
die sie selbst reparieren würde.** Was daraus folgt, steht im nächsten Abschnitt — seit
`000-000-0119` handelt der Job nach dieser Halbierung selbst, statt sie nur zu beschreiben.

**Der Vorfall, an dem das aufgefallen ist.** PR #120 (Dependabot) lief am **2026-11-02** grün,
die zehn `symfony/*`-Advisories kamen am **04.11.**, und der PR wurde am **06.11. gemergt — auf
den Ergebnissen vom 02.11.** GitHub hat ein vier Tage altes Häkchen als Freigabe akzeptiert.
Sechs Zeitplan-Läufe hatten in derselben Zeit täglich gemeldet, dass der Lock verwundbar ist.

**Warum „Require branches to be up to date" das nicht gewesen wäre.** Naheliegend, und
nachgemessen falsch: Zwischen dem 01.11. und dem Merge von #120 hat `master` **keinen einzigen
Commit** bekommen — der einzige Eintrag in diesem Fenster ist der Merge-Commit von #120 selbst
(`8ed4a1f9`, 06.11. 14:35). Der Branch war also die ganze Zeit „up to date"; der Schalter hätte
keinen neuen Lauf erzwungen und das Häkchen vom 02.11. hätte unverändert gezählt. **Er behebt
Veraltung gegenüber `master`, nicht Veraltung gegenüber der Aussenwelt** — und das war hier der
Defekt. Deshalb bleibt er aus, aber mit dieser Begründung statt der alten.

**Was stattdessen trägt, und seit dem 2026-12-17 geschaltet ist:** das Gate läuft
**unmittelbar vor dem Merge erneut**. Die Merge Queue baut aus dem Branch und dem aktuellen
`master` einen Kandidaten und fährt die acht erforderlichen Checks darauf noch einmal — damit
liest `composer audit` die Advisory-Datenbank im Moment des Mergens. Veraltung ist strukturell
ausgeschlossen statt unwahrscheinlich gemacht. Die Entscheidung, die verworfenen Alternativen
und der Vorher/Nachher-Stand des Rulesets stehen in
`an_project/docs/adr/0001-frische-ergebnisse-fuer-aeussere-gates.md`.

**Was das im Alltag heisst:** Ein Merge läuft nicht mehr sofort durch. Der Pull Request wird in
die Queue gestellt, der Kandidat wird gebaut, und erst mit seinen grünen Checks wird gemergt —
am ersten Kandidaten-Lauf gemessen **4m52s** (PR #143, Lauf `50009950135`, 08:25:45 → 08:30:37
UTC; Merge um 08:30:50). Wer vorher „Merge" gedrückt und das Ergebnis gesehen hat, drückt jetzt
„Merge when ready".

**Und der Beleg, dass das keine Kosmetik ist:** Der Merge-Commit von PR #143
(`04d76027e0a39523a4a20c8eb3919076847a75e3`) **ist** der Kandidaten-Ref, auf dem die acht Checks
gelaufen sind. Gemergt wird der Kandidat, nicht der Branch — der geprüfte Stand und der Stand auf
`master` sind bitgenau derselbe.

**Und daneben die Regel, die kein Schalter ersetzt** — die Queue schützt den Merge, nicht die Tage dazwischen: Solange ein Vorfall-Issue mit der
Markierung `zeitplan-rot` offen ist, wird nicht gemergt. Der Meldeweg dafür ist der Job
`melden` in `pipeline.yml` (`tools/ci/zeitplan-melden.sh`) — ebenfalls `000-000-0112`, weil
sechs rote Läufe im November und vier im Dezember beide Male nur durch Zufall oder von Hand
gefunden wurden.

### Wenn ein Pflicht-Check seine eigene Reparatur blockiert

**Festgehalten mit `000-000-0117`, erlebt am 2026-12-09.** An diesem Tag war dieses Repository für
**keinen** Pull Request merge-fähig — nicht wegen eines Fehlers in einer Änderung, sondern weil
`check: Bezugsweg von aussen` am veröffentlichten Paket hängt und dieses Paket aus sich heraus
unbrauchbar geworden war:

```
grüner Bezugsweg   ←  braucht einen neuen Tag auf contentfly-framework-dist
neuer Tag          ←  braucht den Fix auf master
Merge auf master   ←  braucht alle acht Pflicht-Checks grün, Bezugsweg eingeschlossen
```

**Der Kreis ist durch Arbeit an einem Branch nicht zu öffnen.** Das veröffentlichte `v2.5.1`
verlangte `phpmailer/phpmailer: ^6.10`, dessen ganze Reihe seit dem 04.12.2026 Advisories trug;
Composer ≥ 2.9 lädt solche Fassungen bei der Auflösung nicht (`policy.advisories.block`), also
endete `composer install` mit *„Your requirements could not be resolved…"*. Belegt an zwei Läufen:
`48252819853` (vor dem Fix) und `48261209834` (nach dem Fix, sieben Checks grün) — derselbe rote
Bezugsweg, dieselbe Meldung. **Der Check sagte die Wahrheit:** Das ausgelieferte Produkt war
kaputt.

**Wann das wiederkommt:** jedes Mal, wenn eine Abhängigkeit des **veröffentlichten** Pakets ein
Advisory bekommt, für das es **innerhalb der veröffentlichten Constraint** keine Korrektur gibt.
Bei `000-000-0109`, `0111`, `0113` und `0118` trat es nicht auf, weil `^7.4` die Korrektur schon
zuliess — der Lock wanderte, die veröffentlichte Constraint blieb auflösbar.

#### Der Check bleibt erforderlich — und warum

**Entschieden mit `000-000-0117`, ADR 0002.** Die naheliegende Abhilfe wäre, ihn aus der
Pflichtliste eines Pull Requests zu nehmen: Was ein PR nicht beeinflussen kann, soll ihn nicht
blockieren. **Die Prämisse stimmt aber nur zur Hälfte**, und das ist der Grund gegen den Schritt:

`tools/ci/bezugsweg-pruefen.sh` ist eine **Kreuzprobe**. Das Paket `areanet/contentfly` kommt vom
veröffentlichten Artefakt — das kann kein PR ändern. Das Projekt, in das es installiert wird,
kommt dagegen **aus dem Checkout**: `.htaccess`, `bin`, `custom`, `data`, `index.php`, `plugins`,
`favicon.ico`, `robots.txt` (Skript, Abschnitt *Die Wurzel dieses Repos ist zugleich das
Skeleton*). Eine Änderung an diesen Pfaden kann den Check sehr wohl rot machen — und **kein
anderer Check sieht das**: Die Suite läuft gegen das `path`-Repository im Baum,
`check: Vorlagen-Konfiguration` prüft nur, dass keine installierte `custom/config.php` in die
Historie gerät. `Bezugsweg` ist das einzige Gate, das das Skeleton gegen das ausgelieferte Paket
prüft.

Ihn zu verschieben hiesse, diese Hälfte der Deckung aufzugeben — gegen einen Blockadefall, der
vier von fünf Advisory-Runden gar nicht auftrat. Der Job trennt die beiden Hälften deshalb selbst,
und erst wenn das nicht greift, gibt es den Notausgang.

#### Der Job trennt seine Hälften selbst — die erste Antwort auf die Blockade

**Seit `000-000-0119`, ADR 0002 fortgeschrieben.** Eine **Auflösungsprobe** läuft dem eigentlichen
Bezug voran (`tools/ci/bezugsweg-pruefen.sh`, Schritt 0): ein winziges Projekt, das nur das
veröffentlichte Repository und die dokumentierte Constraint nennt und **keine Datei aus dem
Checkout anfasst**. Ist das Paket daraus nicht auflösbar, endet das Skript mit **75**, und der Job
wertet genau diesen einen Code als bestanden.

**Gemeldet wird in einem eigenen Job** (`bezugsweg-melden`), und das ist kein Stilentscheid: Der
Gate-Job läuft im Container `php:8.3-cli`, der kein `gh` mitbringt — nachgemessen im Lauf
`50088714733`, wo der Meldeschritt zunächst *im* Gate-Job sass und genau daran scheiterte. `gh`
nachzuinstallieren wäre der naheliegende und der falsche Weg: Das Gate soll nachweislich **ohne
Zugang** beziehen (`000-000-0087`), also gehört kein Token in seine Umgebung, auch nicht an einem
einzelnen Schritt. Der meldende Job läuft deshalb auf dem nackten Runner, liest den Code als
Job-Output und ist **nicht** erforderlich — er kann das Gate nicht blockieren. Auf
`pull_request` läuft er gar nicht: Dort steht das Ergebnis schon als Annotation am Lauf, und der
Vorfall gehört an den Stand, der die Wirklichkeit abbildet, nicht an einen Vorschlag.

**Was die Unterscheidung trägt, ist eine benannte Konstante und keine Heuristik.** Composer
veröffentlicht seine Austrittscodes in `Composer\Installer`:

| Lage | Composer | Antwort des Gates |
|---|---|---|
| auflösbar | `ERROR_NONE` (0) | läuft weiter, prüft das Skeleton |
| nicht auflösbar | `ERROR_DEPENDENCY_RESOLUTION_FAILED` (2) | **Skript 75 → Job grün**, Vorfall gemeldet |
| github.com nicht erreichbar | `ERROR_GENERIC_FAILURE` (1) | **blockiert** |
| alles andere | — | **blockiert** |

Gemessen gegen das echte Repository: `^2.0` → 0, `^9.0` → 2, abgeschnittenes Netz → 1. Der
Netzfall landet also **nicht** im Freifahrtschein — dieses Gate fällt im Zweifel zu, nicht auf.
`tests/Unit/Ci/BezugswegExitCodesTest.php` nagelt die Zuordnung fest und zusätzlich die beiden
Eingaben der Probe: Wer die Constraint auf etwas Unerfüllbares senkt, bekäme sonst still einen
grünen Pflicht-Check geschenkt.

**Kein `continue-on-error`.** Das würde jeden Fehlschlag verstecken, auch den echten. Was hier
nicht blockiert, ist **ein** benannter Fall — und er schweigt nicht, sondern bekommt über
`tools/ci/zeitplan-melden.sh` ein Issue mit Zustand: offen heisst „noch kaputt", und der nächste
auflösbare Lauf schliesst es von selbst.

#### Der Notausgang — und er hat ein Ende

**Seit `000-000-0119` der Restfall, nicht der Regelweg.** Den Fall vom 2026-12-09 — Paket nicht
auflösbar — fängt die Probe oben ab, ohne dass jemand eine Schutzregel anfasst. Der Notausgang
bleibt für das, was sie *nicht* abfängt: ein tatsächlich gebrochenes Skeleton, ein Abbruch vor der
Aussage, ein Fehlerbild, das noch niemand gesehen hat.

Nur zu gehen, wenn der rote Bezugsweg **nachweislich** am veröffentlichten Paket liegt und nicht
an der Änderung. Prüfen heisst: Lauf auf einem Branch, der die Skeleton-Pfade **nicht** anfasst,
ist ebenfalls rot.

1. **Vorher-Zustand sichern, in dieses Dokument, nicht in eine Datei.** Die Pflichtliste frisch von
   der API lesen und die Contexts **in ihrer Reihenfolge** hier notieren, dazu `updated_at`. Eine
   JSON-Sicherung im Scratchpad ist am nächsten Tag weg.
2. **Genau eine Zeile ändern:** `check: Bezugsweg von aussen` aus `required_status_checks` des
   Rulesets `master-schutz` entfernen — 8 → 7. **Nicht** über `bypass_actors`: Ein Bypass-Actor
   hebt *alle* Regeln auf und bleibt unsichtbar, ein fehlender Context ist eine Zeile im Diff.
3. **Mergen, Tag setzen, ausliefern.** Der Check bleibt sichtbar und rot, nur nicht erforderlich.
4. **Zurückstellen, sobald der Check auf demselben Commit grün wird.** Kein neuer Commit, nur ein
   erneuter Lauf — wird er grün, ist das der Beleg, dass das Release die Ursache war.
5. **Vor dem Schreiben die Ist-Liste gegen das Protokoll prüfen**, programmatisch: Fehlt genau der
   eine dokumentierte Context, wird zurückgestellt. Weicht sie ab, wird **nichts** geschrieben —
   in der Zwischenzeit kann jemand anders an der Liste gedreht haben.

**Solange der Abschnitt im Task kein Ende nennt, ist `master` schwächer geschützt als vorgesehen.**
Eine Regeländerung ohne festgehaltenes Ende ist eine dauerhaft offene Regel, und genau so verliert
man einen Schutz, ohne es zu merken.

**Einmal gegangen, mit Zeiten** (`000-000-0116`, Protokoll im Task `000-000-0117`):

| | |
|---|---|
| Geöffnet | 2026-12-09, **10:11:10 +01:00** — eine Zeile, 8 → 7; PR #134 ging von `BLOCKED` auf `MERGEABLE`/`UNSTABLE` |
| Zurückgestellt | 2026-12-09, **11:34:52 +01:00**, nachdem `v2.6.0` draussen war |
| Der Beleg | Lauf **`48280566302`** auf `3d2ae0b1` — **derselbe** Lauf, der vorher rot war, nur erneut gefahren. Keine Zeile Code dazwischen |

#### Was die Merge Queue daran ändert

**Seit 2026-12-17 ist es enger, nicht weiter** (ADR 0001). Die Queue fährt die acht Checks auf dem
Merge-Kandidaten noch einmal, `Bezugsweg` eingeschlossen. Ein grünes Häkchen von vorher trägt
nicht mehr über den Merge hinweg — in der Blockade heisst das: Sie lässt sich nicht mehr dadurch
umgehen, dass man vor dem Bruch des Pakets grün geworden ist.

Bis `000-000-0119` war der Notausgang damit nicht mehr der bequemste Weg, sondern der einzige.
Seither nimmt die Auflösungsprobe ihm den häufigsten Anlass ab — für die Skeleton-Hälfte bleibt
die Enge dagegen genau so gewollt.

### `check: Lock-Format` — der achte erforderliche Check

**Seit `000-000-0106`, geschaltet am 2026-09-29.** Der Job prüft, ob `composer.lock` von einer zu
alten Composer-Version zurückgestuft wurde; die Begründung und die vier betroffenen Zeilen stehen
in `deployment.md`.

**Warum er erforderlich ist:** Er ist schnell (Sekunden), deterministisch, braucht keine Umgebung
und hatte beim Schalten keine Altlast — der Lock war grün. Damit fehlte ihm nichts, was die
anderen sieben haben. Ein Gate, das nur mitläuft und nicht blockiert, trainiert das Ignorieren;
dieselbe Überlegung wie bei den sechs Checks aus `000-000-0051`.

**Geschaltet am Ruleset `master-schutz`** (*Settings → Rulesets*), nicht unter *Branches* — die
Regel aus `000-000-0051` gilt weiter, zwei Regelwerke nebeneinander widersprechen sich irgendwann.
Die *Bypass list* ist dabei leer geblieben, und die drei anderen Regeln (`deletion`,
`non_fast_forward`, `pull_request`) sind unberührt; nachgeprüft an der Antwort der API.

### Gestapelte Pull Requests

**Einen gestapelten Pull Request erst mergen, wenn seine Basis `master` ist.** Am 2026-09-18
wurden #17–#20 — jeder auf den vorigen Branch aufgesetzt — in ihre Stapel-Basis gemergt statt
nach `master`. GitHub stellt die Basis erst um, wenn der Branch darunter **gelöscht** ist, nicht
schon, wenn er gemergt ist. Folge: Vier Sicherheitsfixes fehlten auf `master`, während die
Tickets, die die Lücken beschreiben, dort schon öffentlich lagen. Nachgeholt mit #21.

Deshalb: unteren PR mergen → **seinen Branch löschen** → prüfen, dass der nächste PR jetzt
`base: master` zeigt → erst dann mergen.

## Wie ein Work Item geschlossen wird — `/done` gilt hier NICHT vollständig

`.an_framework/commands/done.md` beschreibt zwei Wege und nennt den Unterschied ausdrücklich:

> „A team that integrates through a protected branch / Merge Request does **not** run `/done`; it
> pushes the branch and opens the MR instead."

**Mit `000-000-0051` gilt für dieses Projekt der zweite Weg.** Was das konkret heisst:

| `/done`-Schritt | hier |
|---|---|
| Status auf `done`, Häkchen im Elternteil, Changelog-Zeile | **bleibt nötig** — das ist die Buchführung, und die macht kein Merge von selbst |
| `git checkout <integration-branch>` + `git merge --no-ff` | **entfällt** — das macht GitHub beim Merge des Pull Requests |

Die Buchführung wird damit zum **letzten Commit auf dem Branch**, bevor der Pull Request gemergt
wird. Sie hier aufzuschreiben ist der Punkt: Sonst macht sie jeder anders, und der Status im
Backlog läuft der Historie hinterher.

#### Der Auslöser sind die grünen Checks, nicht der Merge

**Sobald die acht Pflicht-Checks grün sind, wird die Buchführung committet und gepusht — erst
dann ist der Pull Request merge-reif.** Nicht auf den Merge warten: Danach ist der Branch weg,
und die Buchführung braucht einen eigenen Branch und einen zweiten Pull Request.

**Dreimal passiert, dreimal mit einem Nachtrags-PR bezahlt:** `000-000-0115` und `000-000-0116`
zusammen mit #138, `000-000-0117` mit #148. `000-000-0118` ist der Gegenfall — dort lief die
Buchführung als letzter Commit mit, und der Nachtrag entfiel.

**Die andere Hälfte der Regel bleibt bestehen und widerspricht dem nicht:** committet wird
bewusst **nach** der Messung, damit der Status ihr nicht vorausläuft. Grün ist der Auslöser,
nicht die Eröffnung des Pull Requests. Der Buchführungs-Commit lässt die acht Checks ein zweites
Mal laufen — das ist richtig so und seit der Merge Queue ohnehin der Normalfall (*Frische
Ergebnisse* oben).

Gemergt wird weiterhin von Hand; `master` ist geschützt.

### Bevor ein Branch gelöscht wird

```
git merge-base --is-ancestor <branch-tip> master
```

**Nicht aus Vorsicht, sondern aus Erfahrung:** Am 2026-09-17 ging ein Commit verloren, weil ein
Pull Request gemergt wurde, bevor ein Push gelandet war — und das Löschen des Branches nahm die
letzte Referenz mit. Wiederhergestellt per `git cherry-pick`, aber nur, weil es auffiel.

## Konflikte in der Buchführung

**Konflikte in `CHANGELOG.md`, `breaking-changes.md` und `migration.md` werden lokal aufgelöst und
mit der Unit-Suite geprüft, nicht im Web-Editor von GitHub.** Seit `000-000-0089`.

Dreimal hat eine Auflösung von Hand die Buchführung beschädigt: Beim Merge von `0068` ging der
Registereintrag aus `0067` verloren, bei #43 und #46 die aus `0079`–`0081`. Bei #52 liess der
Web-Editor die Registerzahl in `migration.md` auf 135 stehen, obwohl es 136 waren —
`MigrationGuideTest` wurde rot, und mit ihm die CI. Lokal läuft dieser Test vor dem Push; im
Web-Editor läuft nichts.

**Der CHANGELOG mergt per `union`** (`.gitattributes`). Seine Konflikte sind immer dieselben: Zwei
Branches hängen im selben Tagesabschnitt Zeilen an dieselbe Stelle, und die richtige Auflösung ist
„beide behalten“. Lokal belegt, am 2026-09-24:

- Zwei Branches mit je einer neuen Zeile im selben Tagesabschnitt: kein Konflikt, beide Zeilen da.
  Die Gegenprobe ohne das Attribut ergibt den Konflikt.
- Der echte Branch von `0088` in den Stand von `0089`: kein Konflikt. Beide legen einen Abschnitt
  `2026-09-24` an, er steht danach nur einmal da, mit den Zeilen beider Tasks.

Der Preis: Die Zeilen stehen in der Reihenfolge „unsere, dann ihre“, nicht zeitlich. Fügen beide
Seiten dieselbe Zeile an, steht sie zweimal da. Beides ist sichtbar und harmlos; eine verlorene
Zeile ist es nicht.

**Nicht für `breaking-changes.md` und `migration.md`.** Registereinträge sind mehrzeilige
Abschnitte, die `union` ineinanderschieben würde. Die Zahl in `migration.md` ist abgeleitet, über
sie wacht `MigrationGuideTest`.

**GitHub beachtet `union` — aber nicht überall.** Nachgerechnet jeweils ohne das Attribut in einem
Wegwerf-Klon (`0089`, korrigiert mit `0099`):

| Merge auf GitHub | ohne `union` | auf GitHub |
|---|---|---|
| *Update branch* auf #59 (`aad3fae7`), #61 (`d7ac08e7`), #62 (`89479f07`) | Konflikt im `CHANGELOG.md` | durchgelaufen, Committer `GitHub`; bei #59 byte-gleich mit dem lokalen `union`-Merge |
| #65 gegen `master` | Konflikt im `CHANGELOG.md` | **Merge-Button gesperrt** (`mergeable_state: dirty`), keine CI |

**Die Konfliktprüfung, die den Merge-Button freigibt, beachtet `union` nicht.** Solange sie einen
Konflikt meldet, startet auch die CI nicht. Bis 2026-09-25 stand hier, ein CHANGELOG-Konflikt sperre
einen Pull Request nicht mehr — belegt war nur *Update branch*, der Rest war geschlossen, nicht gemessen.

**Was zu tun ist, wenn ein PR nur im `CHANGELOG.md` einen Konflikt meldet:** *Update branch* drücken
— GitHub mergt `master` dann mit `union` hinein, ohne Konflikt, und der PR wird mergebar. Gleichwertig
ist ein lokaler Merge von `master` und ein Push. **Nicht** im Web-Editor auflösen.

Für `breaking-changes.md` und `migration.md` gilt die Regel oben unverändert: lokal auflösen.

## Commit language

<!-- de | en — die Baseline ist de. Nur ausfüllen, wenn dieses Projekt auf Englisch
     committet. /commit --de / --en überschreibt es für einen einzelnen Lauf. -->

## Ticket URL base

<!-- z. B. https://tracker.example/browse/ — oder leer lassen, wenn es keinen externen
     Tracker gibt. Reine Doku für Menschen: /commit liest diesen Abschnitt nicht, sondern
     bekommt die vollständige URL als Argument und schreibt sie als eigene `Ticket:`-Zeile,
     nie in `Ref:`. -->

## Deviations from the baseline

- **`/done` mergt hier nicht** — siehe *Wie ein Work Item geschlossen wird* oben. Die Buchführung
  bleibt, der lokale Merge entfällt.
- **Konflikte in der Buchführung werden lokal aufgelöst**, der CHANGELOG mergt per `union` — siehe
  *Konflikte in der Buchführung* oben.

<!-- Nicht ausgefüllt, weil dieses Projekt die Baseline dort nicht verengt: Scopes, Branch
     names, Commit language (de), Ticket URL base (kein externer Tracker). -->
