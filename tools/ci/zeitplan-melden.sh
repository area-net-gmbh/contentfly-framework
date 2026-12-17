#!/bin/sh
#
# Macht aus einem roten Zeitplan-Lauf eine Meldung, die jemanden erreicht — und raeumt sie
# wieder weg, wenn der Lauf gruen ist.
#
# ── WARUM ES DIESES SKRIPT GIBT (000-000-0112) ────────────────────────────────────────
#
# Der Zeitplan-Lauf aus 000-000-0055 hat zweimal genau getan, wofuer er gebaut wurde, und
# beide Male hat es niemanden erreicht:
#
#   05.-10.11.2026   sechs rote Laeufe in Folge (zehn symfony-Advisories vom 04.11.).
#                    Gefunden am 11.11. von Hand, bei der Vorbereitung eines unverwandten
#                    Releases. Dazwischen wurde PR #120 gemergt — auf Check-Ergebnissen
#                    vom 02.11.
#   05.-08.12.2026   vier rote Laeufe in Folge (acht phpmailer-Advisories vom 04.12.).
#                    Aufgegriffen am 09.12., wieder durch eine Meldung von Hand.
#
# GitHub schickt bei einem fehlgeschlagenen Zeitplan-Lauf zwar eine E-Mail — aber nur an das
# Konto, das die Workflow-Datei zuletzt geaendert hat, und das ist weder konfigurierbar noch
# sichtbar fuer den Rest des Teams. Gemessen am Ergebnis: Sie kam nicht an, zweimal nicht.
#
# EIN GATE, DESSEN ROTES ERGEBNIS NIEMANDEN ERREICHT, IST EIN LOGBUCH, KEIN GATE.
#
# ── WARUM EIN ISSUE UND KEINE E-MAIL ──────────────────────────────────────────────────
#
# Ein Issue braucht kein Secret, keinen externen Dienst und keine Adressliste, die
# veraltet. Es ist fuer das ganze Team sichtbar, GitHub benachrichtigt die Watcher des
# Repositories von selbst, und es hat einen Zustand: offen heisst „noch rot".
#
# Eine E-Mail an eine feste Adresse waere die andere Moeglichkeit gewesen. Dagegen spricht,
# dass sie ein Secret braucht (SMTP oder ein Dienst), dass niemand sieht, ob sie ankam, und
# dass sie keinen Zustand hat — zehn Mails sagen nicht, ob das Problem noch besteht.
#
# ── WARUM EIN ISSUE UND NICHT ZEHN ────────────────────────────────────────────────────
#
# Sechs rote Laeufe duerfen nicht sechs Issues erzeugen. Eine Liste unbearbeiteter
# Bot-Issues ist schlimmer als keine: Sie trainiert das Wegklicken — dieselbe Ueberlegung,
# aus der .github/dependabot.yml seine Pull Requests gruppiert.
#
# Deshalb: EIN Issue je Vorfall, erkannt an der Markierung (Label). Jeder weitere rote Lauf
# haengt einen Kommentar an — das ist das „immer noch rot", und es benachrichtigt erneut,
# ohne die Liste zu verlaengern. Ist der Lauf wieder gruen, wird das Issue kommentiert und
# GESCHLOSSEN; sonst steht nach der Reparatur eine Meldung offen, die nicht mehr gilt, und
# das ist wieder ein Logbuch.
#
# ── WARUM ALS SKRIPT UND NICHT IM YAML ────────────────────────────────────────────────
#
# Dieselbe Begruendung wie bei audit.sh und prepare-test-environment.sh: Eine
# Pipeline-Definition, deren Schritte man nur in der Pipeline ausprobieren kann, ist beim
# Suchen eines Fehlers nutzlos. Dieses Skript laeuft lokal mit denselben Variablen.
#
# Lokal ausprobieren (schreibt echte Issues — also gegen ein Testrepository oder mit
# ERGEBNIS=gruen bei geschlossenem Vorfall, was nichts tut):
#
#   GH_TOKEN=$(gh auth token) GITHUB_REPOSITORY=area-net-gmbh/contentfly-framework \
#   ERGEBNIS=gruen LAUF_URL=https://example.invalid BEFUND="" sh tools/ci/zeitplan-melden.sh

set -eu

# ── Eingaben ──────────────────────────────────────────────────────────────────────────
#
# ERGEBNIS  rot | gruen   — vom Workflow aus den needs-Ergebnissen gebildet
# BEFUND    Freitext      — welche Jobs rot waren; darf leer sein
# LAUF_URL  URL           — der Lauf, um den es geht
# MARKIERUNG Label        — woran ein bestehender Vorfall erkannt wird

: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY ist nicht gesetzt}"
: "${ERGEBNIS:?ERGEBNIS ist nicht gesetzt (rot|gruen)}"
LAUF_URL="${LAUF_URL:-}"
BEFUND="${BEFUND:-}"
MARKIERUNG="${MARKIERUNG:-zeitplan-rot}"

# ── Die Texte sind Parameter (000-000-0119) ───────────────────────────────────────────
#
# Die Zustandslogik darunter ist unverändert: ein Vorfall je Markierung, Kommentar beim
# zweiten Mal, Kommentar und Schliessen bei Entwarnung. Nur die vier menschenlesbaren
# Zeichenketten sind herausgezogen, damit ein zweiter Meldefall nicht eine zweite Kopie
# dieser Zustandsmaschine braucht. DIE VORGABEN SIND WÖRTLICH DIE BISHERIGEN — für den
# Aufrufer aus 000-000-0112 ändert sich dadurch kein Zeichen.
SACHE="${SACHE:-Zeitplan-Lauf}"
LABEL_TEXT="${LABEL_TEXT:-Ein geplanter Pipeline-Lauf ist rot (000-000-0112)}"
TITEL="${TITEL:-Zeitplan-Lauf ist rot}"
EINLEITUNG="${EINLEITUNG:-Der tägliche Pipeline-Lauf (06:00 UTC) ist fehlgeschlagen.}"
if [ -z "${ERLAEUTERUNG:-}" ]; then
    # Quotiertes Here-Doc: Backticks und $ bleiben stehen, wie sie dastehen.
    ERLAEUTERUNG=$(cat <<'ERLAEUTERUNG_EOF'
**Was das heisst.** Der Zeitplan-Lauf prüft den committeten Lock gegen die
Advisory-Datenbank und das veröffentlichte Paket gegen seinen Bezugsweg — beides sind
**veränderliche äussere Quellen**. Ein roter Lauf ohne neuen Commit heisst deshalb nicht,
dass jemand etwas kaputt gemacht hat, sondern dass sich die Aussenwelt geändert hat.

**Solange dieses Issue offen ist, wird auf `master` nicht gemergt.** Das Gate hängt an
keinem Branch: Ein grünes Häkchen an einem Pull Request kann älter sein als der Befund.

**Was zu tun ist.** Den Lauf öffnen, das rote Gate lesen, und danach:

- `check: composer audit` rot → neue Advisories im Lock. Weg: ein eigener Task, Lock
  heben (zuletzt `000-000-0118`), Pull Request.
- `check: Lock-Format` rot → der Lock wurde von einer zu alten Composer-Version
  zurückgestuft.
- `check: Bezugsweg von aussen` rot → das **veröffentlichte** Paket ist nicht mehr
  beziehbar. Das repariert kein Lock-Bump, sondern erst ein Release — und es kann die
  Zirkularität aus `000-000-0117` auslösen: ohne Merge kein Tag, ohne Tag kein grüner
  Bezugsweg, ohne grünen Bezugsweg kein Merge. Der Ausweg steht in
  `an_project/docs/git.md`, Abschnitt *Der Notausgang — und er hat ein Ende*.
ERLAEUTERUNG_EOF
)
fi

if [ "$ERGEBNIS" != "rot" ] && [ "$ERGEBNIS" != "gruen" ]; then
    echo "✗ ERGEBNIS muss 'rot' oder 'gruen' sein, nicht '$ERGEBNIS'." >&2
    exit 1
fi

command -v gh >/dev/null 2>&1 || {
    echo "✗ gh ist nicht im PATH. Auf ubuntu-latest ist es vorhanden; lokal: brew install gh" >&2
    exit 1
}

# ── Den laufenden Vorfall finden ──────────────────────────────────────────────────────
#
# --state open, damit ein geschlossener Vorfall nicht fortgeschrieben wird: Eine neue Runde
# roter Laeufe ist ein neuer Vorfall und bekommt ein neues Issue. Das ist Absicht — sonst
# haette man am Ende einen einzigen, jahrelang offenen Sammel-Thread, in dem niemand sieht,
# was gerade gilt.
#
# --json/--jq statt Prosa: gh gibt Listen lokalisiert aus, und auf Text zu greppen waere
# dieselbe Falle, vor der an_project/docs/git.md bei git warnt.

VORFALL=$(gh issue list \
    --repo "$GITHUB_REPOSITORY" \
    --label "$MARKIERUNG" \
    --state open \
    --limit 1 \
    --json number \
    --jq '.[0].number // empty')

# ── Gruen: aufraeumen, falls etwas offen war ──────────────────────────────────────────

if [ "$ERGEBNIS" = "gruen" ]; then
    if [ -z "$VORFALL" ]; then
        echo "✓ $SACHE gruen, kein offener Vorfall — nichts zu tun."
        exit 0
    fi

    gh issue comment "$VORFALL" --repo "$GITHUB_REPOSITORY" --body \
"**Wieder grün.** Der Lauf ist durchgelaufen: $LAUF_URL

Dieses Issue wird damit geschlossen. Eine neue Runde roter Läufe öffnet ein neues."

    gh issue close "$VORFALL" --repo "$GITHUB_REPOSITORY"

    echo "✓ Vorfall #$VORFALL geschlossen — $SACHE wieder gruen."
    exit 0
fi

# ── Rot: fortschreiben oder eroeffnen ─────────────────────────────────────────────────

if [ -n "$VORFALL" ]; then
    gh issue comment "$VORFALL" --repo "$GITHUB_REPOSITORY" --body \
"**Immer noch rot.** $(date -u '+%Y-%m-%d %H:%M UTC')

$BEFUND

Lauf: $LAUF_URL"

    echo "✓ Vorfall #$VORFALL fortgeschrieben — Lauf weiterhin rot."
    exit 0
fi

# Das Label muss es geben, sonst weist `gh issue create` den Aufruf ab.
#
# NACHSEHEN STATT ANLEGEN UND DEN FEHLER SCHLUCKEN: Der naheliegende Einzeiler waere
# `gh label create … || true`. Der verschluckt aber nicht nur das erwartete „already
# exists", sondern auch jeden anderen Grund, aus dem das Anlegen scheitert — fehlende
# Berechtigung zum Beispiel. Dann faellt erst `gh issue create` um, und die Meldung zeigt
# auf die falsche Stelle. Das ist genau der Befund aus 000-000-0029, eine Ebene kleiner.
LABEL_VORHANDEN=$(gh label list \
    --repo "$GITHUB_REPOSITORY" \
    --limit 200 \
    --json name \
    --jq "[.[] | select(.name == \"$MARKIERUNG\")] | length")

if [ "$LABEL_VORHANDEN" = "0" ]; then
    gh label create "$MARKIERUNG" \
        --repo "$GITHUB_REPOSITORY" \
        --color B60205 \
        --description "$LABEL_TEXT"
fi

gh issue create \
    --repo "$GITHUB_REPOSITORY" \
    --label "$MARKIERUNG" \
    --title "$TITEL — $(date -u '+%Y-%m-%d')" \
    --body \
"$EINLEITUNG

$BEFUND

Lauf: $LAUF_URL

---

$ERLAEUTERUNG

Dieses Issue schliesst sich selbst beim nächsten grünen Lauf."

echo "✓ Vorfall eroeffnet — $SACHE ist rot."
