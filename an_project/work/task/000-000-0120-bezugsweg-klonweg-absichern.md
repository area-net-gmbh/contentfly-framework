---
id: 000-000-0120
title: ZURÜCKGEZOGEN — Duplikat von 000-000-0107: Der Bezugsweg-Check fällt bei einem API-Ausfall still auf SSH zurück und blockiert dann den Merge
status: done
depends_on: []
---

# ZURÜCKGEZOGEN — Duplikat von 000-000-0107: Der Bezugsweg-Check fällt bei einem API-Ausfall still auf SSH zurück und blockiert dann den Merge

## Zurückgezogen — nicht umgesetzt

**Dieser Task ist ein Duplikat von [`000-000-0107`](000-000-0107-bezugsweg-host-key.md) und wurde
am 2026-12-17 ohne Umsetzung geschlossen.** `status: done` heisst hier **nicht** „erledigt",
sondern „aus dem Backlog genommen" — das Framework kennt keinen eigenen Status dafür, deshalb
steht es im Titel.

`000-000-0107` beschreibt denselben Befund seit dem **2026-09-29** — `Host key verification
failed` beim Klon von `git@github.com:…-dist.git`, vorübergehend, Wiederholungslauf grün, und
dieselbe offene Frage *„warum überhaupt SSH, wenn `PAKET_REPO_URL` HTTPS ist?"*. Es war sogar
weiter: drei belegte Fälligkeiten statt einer, die Fehlstelle auf den Composer-VCS-Spiegel
eingegrenzt, und Acceptance Criteria, die `StrictHostKeyChecking=no` ausdrücklich ausschliessen
und eine Fingerprint-Verifikation verlangen.

**Übernommen nach `000-000-0107` wurde, was dieser Task tatsächlich beitrug** (dort als
*Nachtrag 2026-12-17*):

1. Die **vierte Fälligkeit** vom 2026-12-17 — die erste auf einem Merge-Kandidaten, wo ein roter
   Check nicht nur rot macht, sondern aus der Queue wirft.
2. Die **Ratenlimit-Vermutung** zur offenen Frage „warum SSH": unangemeldete GitHub-API-Abfragen,
   60 pro Stunde je geteilter Runner-IP.

**Warum er trotzdem stehen bleibt:** Ein Work Item wird nach der Framework-Regel nie verschoben
oder umnummeriert, weil seine Id in Branch-Namen und `Ref:`-Zeilen steht. Der Eintrag bleibt
deshalb als Verweis erhalten. Gearbeitet wird unter `000-000-0107`.

**Der Grund für das Duplikat gehört dazu:** Beim Anlegen wurde der Backlog nicht nach dem Befund
durchsucht — die Regel aus `.an_framework/AGENT-GUIDE.md`, *Context discipline*, verlangt genau
diese eine bounded Suche über `an_project/work`, und sie wäre hier fündig geworden.

Der ursprüngliche Context bleibt unverändert darunter stehen.

## Context

**Am 2026-12-17 um 10:21 UTC hat `check: Bezugsweg von aussen` einen Merge verhindert, und zwar
aus einem Grund, der mit dem Produkt nichts zu tun hatte.** PR #145 lag in der Merge Queue, der
Kandidaten-Lauf `50030414606` war rot, der Eintrag wurde ausgeworfen — bei sieben grünen Checks und
einem roten:

```
→ composer install gegen https://github.com/area-net-gmbh/contentfly-framework-dist.git
| Failed to clone the git@github.com:area-net-gmbh/contentfly-framework-dist.git repository
| Host key verification failed.
```

**Der Job geht über HTTPS hinein, Composer schaltet auf SSH um.** Das ist kein Auflösungsfehler und
keine Advisory-Blockade — der Klon scheitert, bevor überhaupt aufgelöst wird. Es ist also **nicht**
die Zirkularität aus `000-000-0117`.

### Was nachgeprüft ist

| Prüfung | Ergebnis |
|---|---|
| Ist `contentfly-framework-dist` öffentlich? | **ja** — `private: false`, nicht archiviert |
| Anonym erreichbar? | API **HTTP 200**, git-Protokoll (`info/refs?service=git-upload-pack`) **HTTP 200** |
| Hat der Job einen SSH-Schlüssel? | **nein, mit Absicht** — der Deploy Key ist mit `000-000-0087` entfernt worden, weil dist öffentlich wurde. Damit gibt es auch kein `known_hosts`, daher *Host key verification failed* |
| Geht es vorüber? | **ja** — derselbe Kandidat, keine Zeile Code dazwischen: Lauf `50032564387` acht von acht grün, PR #145 gemergt als `c3e089c4` |

**Der Fehlschlag ist damit als vorübergehend belegt, aber nicht als harmlos.** Auf dem Pull Request
selbst war derselbe Check zwanzig Minuten vorher grün; rot wurde er erst auf dem Merge-Kandidaten.

### Die Vermutung, und warum sie noch keine Feststellung ist

Composers VCS-Treiber für GitHub fällt auf `git@github.com:` zurück, wenn die GitHub-API-Abfrage
fehlschlägt. Unangemeldete Abfragen von Actions-Runnern laufen gegen ein Limit von **60 pro Stunde
je IP**, und die IPs sind zwischen Kunden geteilt. Das passt zum Bild: dieselbe URL, derselbe Code,
meist grün, gelegentlich rot.

**Belegt ist das nicht.** Im Lauf-Log steht die API-Antwort nicht; sichtbar ist nur der
SSH-Fallback. Wer das als Ursache aufschreibt, ohne es zu messen, hat geraten — und würde beim
nächsten Mal am falschen Ende suchen.

### Warum das jetzt teurer ist als früher

Zwei Entscheidungen von heute treffen hier zusammen:

- **ADR 0002** (`000-000-0117`) hält den Check als Pflicht-Check fest — begründet mit der
  Kreuzprobe, die dieser Befund nicht berührt. Die Entscheidung steht; ihr **Preis** ist höher als
  dort beschrieben, weil zum seltenen Blockadefall ein gelegentlicher Ausfall ohne Produktbezug
  hinzukommt.
- **ADR 0001** schaltet die Merge Queue scharf. Ein vorübergehender Ausfall wirft den Eintrag aus
  der Queue, statt nur einen Haken rot zu färben — gemessen am 17.12. Bei mehreren Einträgen trifft
  es auch die Wartenden.

## Acceptance criteria

- [ ] **Die Ursache ist gemessen, nicht vermutet.** Belegt wird, ob Composer tatsächlich wegen
      einer fehlgeschlagenen GitHub-API-Abfrage auf SSH umschaltet — etwa, indem der Job die
      Abfrage selbst protokolliert oder Composer mit erhöhter Ausführlichkeit läuft. Zeigt sich eine
      andere Ursache, gilt diese; die Vermutung aus dem Context ist dann zu **ersetzen**, nicht zu
      ergänzen.
- [ ] **Der Klonweg ist abgesichert**, sodass ein API-Ausfall den Check nicht mehr rot macht. In
      Frage kommen: Composer einen Token mitgeben (`GITHUB_TOKEN` des Laufs, kein eigenes Secret),
      den Bezug am VCS-Treiber vorbeiführen, oder den SSH-Fallback abschalten. Die Wahl ist zu
      begründen, nicht nur zu treffen.
- [ ] **Der Check prüft weiterhin denselben Weg wie ein echtes Projekt.** Das ist die Grenze: Ein
      Token, den ein Projekt draussen nicht hat, darf den Bezug nicht erst möglich machen — sonst
      prüft das Gate einen Weg, den niemand fährt, und genau dagegen ist es gebaut
      (`bezugsweg-pruefen.sh`, Kopf: *„Ein Weg, den niemand fährt, verrottet"*). Belegt an einem
      Lauf **ohne** Token, der weiterhin grün wird, solange die API antwortet.
- [ ] **Ein Ausfall bleibt unterscheidbar von einem echten Befund.** Wird der Klon doch einmal
      unmöglich, sagt die Meldung, dass es am Bezugsweg liegt und nicht am Paket — die heutige
      Meldung sagt beides gleich laut.
- [ ] **ADR 0002 ist um diesen Preis ergänzt**, mit Lauf-Id und Datum. Die Entscheidung selbst
      bleibt; was fehlt, ist der ehrliche Eintrag, dass der Pflicht-Check auch ohne Produktfehler
      blockieren kann.
- [ ] **Belegt, dass es hält:** Nach der Absicherung läuft der Check zehnmal hintereinander grün
      (`workflow_dispatch` genügt), ohne einen einzigen SSH-Fallback im Log.

## Verification

```sh
# Der rote Lauf, der diesen Task ausgeloest hat, und die gruene Wiederholung
gh run view 50030414606 --json conclusion,headBranch
gh run view 50032564387 --json conclusion,headBranch

# Ist dist oeffentlich und anonym erreichbar?
gh api repos/area-net-gmbh/contentfly-framework-dist --jq '.private'
curl -s -o /dev/null -w '%{http_code}\n' \
  'https://github.com/area-net-gmbh/contentfly-framework-dist.git/info/refs?service=git-upload-pack'

# Der Job und sein Skript
sed -n '/^  bezugsweg:/,/^  test:/p' .github/workflows/pipeline.yml
sh -n tools/ci/bezugsweg-pruefen.sh
```

## Was dieser Task nicht anfasst

- **Die Zirkularität** aus `000-000-0117` — dort ist das veröffentlichte Paket wirklich kaputt.
  Hier ist es in Ordnung und nur nicht erreichbar. Die beiden Fehlerbilder sehen im Lauf gleich
  aus; sie auseinanderzuhalten ist Sache von `000-000-0119`.
- **Die Trennung der beiden Hälften des Jobs** — `000-000-0119`.
- **Die Entscheidung aus ADR 0002.** Dieser Task senkt ihren Preis, er nimmt sie nicht zurück.
