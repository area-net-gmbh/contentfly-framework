#!/bin/sh
#
# Fährt den Weg, den ein neues Projekt geht (011-002-0004).
#
# Frisches Verzeichnis AUSSERHALB dieses Repos, Skeleton-Dateien hinein, `composer install`
# gegen das Paket-Repository, Installation, ein API-Aufruf. Was hier grün ist, kann ein
# Projekt auf einem beliebigen Rechner auch.
#
# ── Warum das ein Gate ist und keine Notiz im Runbook ─────────────────────────────────
#
# Ein Weg, den niemand fährt, verrottet. Der Bezug über das Paket-Repository hängt an
# Dingen, die sich ändern, ohne dass jemand an dieses Projekt denkt: an einem Tag, der
# fehlt, an einem Deploy Key, der abläuft, an einem `version`-Feld, das jemand gut gemeint
# zurücklegt. Jedes davon meldet sich hier — und sonst erst bei dem, der das nächste
# Projekt aufsetzt.
#
# ── Was es NICHT tut ──────────────────────────────────────────────────────────────────
#
# Es fährt ausdrücklich NICHT gegen das `path`-Repository dieses Baums. Liefe es im Baum,
# bewiese es nichts: `composer install` fände das Paket lokal, und dass es von aussen nicht
# beziehbar ist, fiele niemandem auf. Deshalb das Verzeichnis ausserhalb, deshalb die
# Gegenprobe an `composer.lock` weiter unten.
#
# Erwartete Umgebung:
#
#   CONTENTFLY_TEST_DB_HOST / _PORT / _USER / _PASSWORD   Datenbank für die Installation
#   PAKET_REPO_URL                                        Vorgabe: die echte URL
#
# KEIN ZUGANG NÖTIG (000-000-0087). Bis dahin brauchte dieser Lauf GIT_SSH_COMMAND mit einem
# Deploy Key, weil das Paket-Repository privat war. Es ist öffentlich; die URL unten ist HTTPS.
# Damit läuft dieses Gate auch LOKAL, ohne Sondervariablen — und genau das war der Punkt:
# Zweimal scheiterte die Abnahme in 000-000-0086 an der Umgebung statt am Paket, beide Male
# mit "Repository not found".

set -eu

. "$(dirname "$0")/schritt.sh"

WURZEL=$(cd "$(dirname "$0")/../.." && pwd)
PAKET_REPO_URL="${PAKET_REPO_URL:-https://github.com/area-net-gmbh/contentfly-framework-dist.git}"
DB_NAME="${BEZUGSWEG_DB_NAME:-bezugsweg_probe}"
ADRESSE="${BEZUGSWEG_ADRESSE:-127.0.0.1:8146}"

# DIE CONSTRAINT STEHT AN EINER STELLE, und sie ist dieselbe wie im Runbook und in
# `migration.md`. Das ist Absicht: Eine Constraint, die in der Doku anders steht als im Gate,
# prüft einen anderen Weg als den beschriebenen.
#
# Bis `011-004-0003` stand hier `^2.0@RC`, weil es nur Vorab-Tags gab und Composer die bei
# Standard-Stabilität nicht nimmt. Seit `v2.0.0` gesetzt ist, steht hier die Constraint, die
# auch ein Projekt schreibt — und damit prüft dieses Gate ab jetzt genau das: dass `^2.0` ohne
# Zusatz eine **stabile** Version zieht. Käme `v2.0.0` abhanden, fiele der Lauf hier auf
# "could not be found" statt still auf einen Vorab-Tag zurück.
CONSTRAINT="${BEZUGSWEG_CONSTRAINT:-^2.0}"

PROJEKT=$(mktemp -d)
aufraeumen() {
    if [ -n "${SERVER_PID:-}" ]; then
        kill "$SERVER_PID" 2>/dev/null || true
        # Ohne das `wait` meldet die Shell den beendeten Hintergrundprozess als
        # „Terminated" ans Log — eine Zeile, die wie ein Fehler aussieht und keiner ist.
        wait "$SERVER_PID" 2>/dev/null || true
    fi
    rm -rf "$PROJEKT"
}
trap aufraeumen EXIT

echo "→ Projekt in $PROJEKT (ausserhalb von $WURZEL)"

# ── 0. Ist das veröffentlichte Paket überhaupt auflösbar? (000-000-0119) ───────────────
#
# WARUM DIESER SCHRITT VOR ALLEN ANDEREN STEHT. Dieses Gate prüft zwei Dinge in einem
# Ergebnis, und sie haben verschiedene Besitzer:
#
#   a) Passt das SKELETON zum Paket?            → Eigenschaft DIESER Änderung    → blockiert
#   b) Ist das veröffentlichte PAKET auflösbar?  → Aussage über das letzte Release → blockiert NICHT
#
# Fallen beide in einen roten Haken, blockiert ein unbrauchbares Release jeden Pull Request —
# auch den, der es repariert. Am 2026-12-09 war dieses Repository deshalb für keinen Pull
# Request merge-fähig (Läufe 48252819853 und 48261209834, ADR 0002).
#
# WAS DIE UNTERSCHEIDUNG TRÄGT — und es ist keine Heuristik auf Meldungstexten: Composer
# führt seine Austrittscodes als benannte Konstanten in Composer\Installer.
#
#   ERROR_NONE                        = 0   auflösbar
#   ERROR_GENERIC_FAILURE             = 1   alles andere, Netz und Infrastruktur eingeschlossen
#   ERROR_DEPENDENCY_RESOLUTION_FAILED = 2  die Abhängigkeiten gehen nicht auf
#   ERROR_NO_LOCK_FILE_FOR_PARTIAL_UPDATE = 3
#   ERROR_LOCK_FILE_INVALID           = 4
#
# Gemessen gegen das echte Paket-Repository, jeweils mit dieser Probe:
#
#   ^2.0   EXIT 0   "Lock file operations"              auflösbar
#   ^9.0   EXIT 2   "could not be resolved"             Release kaputt — Fall b
#   ^99.0  EXIT 2   "could not be resolved"             Release kaputt — Fall b
#   ^2.0 mit unerreichbarem github.com
#          EXIT 1   "Failed to connect to github.com"   Infrastruktur — NICHT Fall b
#
# Der Netzfall landet also auf 1 und bleibt damit blockierend. Nur die 2 ist der Freifahrtschein,
# und sie ist der eng gefasste. ALLES ANDERE BLEIBT BLOCKIEREND, auch ein unbekannter Code:
# Dieses Gate fällt im Zweifel zu, nicht auf.
#
# DIE PROBE BENUTZT KEINE EINZIGE SKELETON-DATEI. Ihre Eingaben sind PAKET_REPO_URL und
# CONSTRAINT, sonst nichts — damit ist ihr Ergebnis per Konstruktion unabhängig von dem, was
# ein Pull Request am Baum ändert. Beide Vorgaben sind in tests/Unit/Ci/BezugswegExitCodesTest
# festgenagelt: Wer sie verstellt, um sich einen grünen Haken zu holen, macht die Testsuite rot —
# und die ist ebenfalls ein Pflicht-Check.
#
# KEIN continue-on-error. Der Job wertet den Code 75 aus und MELDET ihn über den Weg aus
# 000-000-0112, mit Zustand: offen heisst „noch kaputt", und der nächste auflösbare Lauf
# schliesst den Vorfall selbst. Ein Gate, dessen rotes Ergebnis niemanden erreicht, wäre ein
# Logbuch und kein Gate.

PROBE=$(mktemp -d)
cat > "$PROBE/composer.json" <<JSON
{
    "name": "probe/aufloesbar",
    "repositories": [
        { "type": "vcs", "url": "$PAKET_REPO_URL", "no-api": true }
    ],
    "require": {
        "areanet/contentfly": "$CONSTRAINT"
    },
    "config": {
        "github-protocols": ["https"]
    }
}
JSON

# Absichtlich NICHT über `schritt`: Hier ist der Austrittscode das Messergebnis, und `schritt`
# bricht bei jedem Fehlschlag ab. `|| PROBE_CODE=$?` fängt ihn, ohne `set -e` auszuhebeln.
PROBE_CODE=0
( cd "$PROBE" && composer update --dry-run --no-interaction --no-progress     >"$PROBE/log" 2>&1 ) || PROBE_CODE=$?

if [ "$PROBE_CODE" -eq 2 ]; then
    echo "→ Das veröffentlichte Paket ist nicht auflösbar — das kann kein Pull Request ändern."
    echo "    Constraint  $CONSTRAINT"
    echo "    Quelle      $PAKET_REPO_URL"
    echo "    Composer     ERROR_DEPENDENCY_RESOLUTION_FAILED (2)"
    sed -n '1,20p' "$PROBE/log" | sed 's/^/    | /'
    rm -rf "$PROBE"
    # 75 = EX_TEMPFAIL aus sysexits.h: „temporärer Fehlschlag, nicht die Schuld des Aufrufers".
    # Ein Code ausserhalb von Composers 0-4, damit er sich mit keinem von ihnen verwechseln kann.
    exit 75
fi

if [ "$PROBE_CODE" -ne 0 ]; then
    echo "✗ Die Auflösungsprobe ist mit Code $PROBE_CODE gescheitert — das ist NICHT der Fall"
    echo "  \"Release kaputt\" (der wäre 2), also bleibt es blockierend."
    sed -n '1,20p' "$PROBE/log" | sed 's/^/  | /'
    rm -rf "$PROBE"
    exit "$PROBE_CODE"
fi

echo "  ✓ $CONSTRAINT ist aus dem veröffentlichten Repository auflösbar"
rm -rf "$PROBE"

# ── 1. Die Dateien, mit denen ein Projekt startet ──────────────────────────────────────
#
# Die Wurzel dieses Repos ist zugleich das Skeleton (007-001-0004) — abzüglich dessen, was
# nur der Entwicklung dient. Was hier kopiert wird, ist genau diese Liste.

for eintrag in .htaccess bin custom data index.php plugins favicon.ico robots.txt; do
    cp -R "$WURZEL/$eintrag" "$PROJEKT/"
done

cat > "$PROJEKT/composer.json" <<JSON
{
    "name": "probe/bezugsweg",
    "type": "project",
    "license": "proprietary",
    "repositories": [
        { "type": "vcs", "url": "$PAKET_REPO_URL", "no-api": true }
    ],
    "require": {
        "areanet/contentfly": "$CONSTRAINT",
        "vlucas/phpdotenv": "^5.6"
    },
    "config": {
        "github-protocols": ["https"]
    },
    "autoload": {
        "psr-4": { "Custom\\\\": "custom/", "Plugins\\\\": "plugins/" }
    }
}
JSON

# ── Warum "no-api" und "github-protocols" dort stehen (000-000-0107) ──────────────────
#
# WAS OHNE SIE PASSIERT, viermal belegt (2026-09-29, zweimal 2026-11-27, 2026-12-17):
#
#     Failed to clone the git@github.com:…-dist.git repository
#     Host key verification failed.
#
# Ein SSH-Klon, obwohl PAKET_REPO_URL HTTPS ist und dieser Lauf keinen Schlüssel hat. Die
# Ursache steht in Composer selbst, nicht in diesem Skript — nachgelesen in composer 2.10.3:
#
#   1. GitHubDriver::initialize() fragt die GitHub-REST-API nach den Metadaten
#      (fetchRootIdentifier). Dieser Lauf hat KEIN Token, also zählt GitHub ihn gegen
#      60 Anfragen pro Stunde und IP — und Actions-Runner teilen sich ihre IPs.
#   2. Antwortet die API mit 401, 403 (Ratenlimit) oder 404, ruft GitHubDriver::getContents()
#      attemptCloneFallback() auf (Zeilen 496, 526, 578).
#   3. attemptCloneFallback() nimmt generateSshUrl() — fest verdrahtet, ohne Protokollwahl:
#      "git@github.com:owner/repo.git" (Zeile 470).
#   4. Ohne Schlüssel und ohne known_hosts endet das bei der Host-Key-Prüfung.
#
# WARUM EIN HINTERLEGTER HOST-KEY NICHT HILFT — der Vorschlag, unter dem dieser Task
# ursprünglich stand. Gemessen mit den drei verifizierten Schlüsseln aus api.github.com/meta
# in known_hosts: Die Host-Key-Prüfung geht durch, und der Klon scheitert eine Zeile später an
#
#     git@github.com: Permission denied (publickey).
#
# Ein ÖFFENTLICHES Repository ist über SSH ohne Schlüssel trotzdem nicht lesbar. Ein Host-Key
# tauscht nur die Fehlermeldung aus, nicht das Ergebnis. Deshalb steht hier keiner.
#
# WAS STATTDESSEN TRÄGT, beide Zeilen und beide nötig:
#
#   "no-api": true                    GitHubDriver springt sofort auf setupGitDriver($this->url)
#                                     und kehrt zurück (Zeile 82-85) — die API-Abfrage aus
#                                     Schritt 1 findet gar nicht erst statt, also auch der
#                                     Fallback aus Schritt 2 nicht.
#   "github-protocols": ["https"]     Der Git-Treiber geht die Protokolle der Reihe nach durch
#                                     (Util/Git.php Zeile 155-169). Steht "ssh" in der Liste —
#                                     und die Voreinstellung ist ["https","ssh","git"] —, wird
#                                     es nach einem HTTPS-Fehlschlag doch noch versucht.
#
# GEMESSEN im Container mit leerem known_hosts, am Repository-Namen ein Zeichen verdreht,
# damit die API 404 antwortet (derselbe Fallback-Pfad wie beim Ratenlimit):
#
#   heute                                 "Failed to clone the git@github.com:…"
#                                         "Host key verification failed."
#   nur no-api                            "via https, ssh protocols" → Host key verification failed
#   no-api + github-protocols:["https"]   "via https protocols, aborting." — kein ssh mehr
#
# WAS DAS KOSTET: Die METADATEN kommen jetzt aus einem Spiegel-Klon statt aus der API. Das
# dist-Repository ist 1,4 MB gross, und der Klon liegt danach in ~/.composer/cache/vcs.
#
# WAS ES NICHT KOSTET — und das ist der Grund, warum 000-000-0087 unten unberührt bleibt:
# "no-api" betrifft die Metadaten, "preferred-install" den DOWNLOAD. Zwei verschiedene Dinge.
# Gemessen: Im Lock steht nach der Umstellung weiterhin
#
#     dist = https://api.github.com/repos/…/zipball/64644f06…
#
# Heruntergeladen wird also nach wie vor das Zip, nicht der Klon. "preferred-install: source"
# ist weiterhin abwesend und weiterhin zu Recht abwesend; die Aussage unten gilt unverändert.
# Und die Zusage "der Lauf braucht keinen Zugang" gilt erst recht — HTTPS ohne Token ist genau
# das, und eine API-Quote hängt jetzt nicht mehr dazwischen.
# Begründung und erwogene Alternativen: an_project/docs/adr/0003-bezugsweg-ohne-github-api.md
#
# ── preferred-install: source stand hier und ist entfallen (000-000-0087) ──────────────
#
# Composer bezieht ein Paket am liebsten als `dist`, also als Zip, und holt dieses Zip über
# die GitHub-REST-API. Die kennt keinen SSH-Deploy-Key: Bei einem PRIVATEN Repository
# antwortete sie `404 Not Found`, was aussieht, als gäbe es das Paket nicht. `source` hiess
# klonen statt herunterladen und ging über SSH.
#
# Das Repository ist öffentlich, die API liefert das Zip ohne Anmeldung. Die Zeile wäre jetzt
# nicht nur entbehrlich, sondern falsch: Sie erzwänge einen vollen Klon, wo ein Zip genügt —
# und sie prüfte damit einen Weg, den die Doku nicht mehr beschreibt.
#
# WAS DAS GATE DAMIT MEHR PRÜFT ALS VORHER: Der Lauf braucht keinen Zugang. Scheitert er,
# liegt es am Paket und nicht an einem Schlüssel.

# ── 2. Beziehen ────────────────────────────────────────────────────────────────────────

cd "$PROJEKT"
schritt "composer install gegen $PAKET_REPO_URL" \
    composer install --no-interaction --no-progress

# ── 3. Gegenprobe: kam es wirklich aus dem Paket-Repository? ───────────────────────────
#
# Die zwei Fehlschläge, die hier still durchgingen, wenn niemand nachsieht:
#
#   - Die Quelle ist ein PFAD. Dann lief der Lauf doch im Baum und beweist nichts.
#   - Die Version ist `dev-…`. Dann hat Composer die Tags nicht gesehen — genau der Fehler
#     aus 011-002-0003, bei dem ein `version`-Feld im Paket-Manifest jeden Tag verwarf.
#     Der Lauf wäre grün, und das Paket wäre trotzdem unbrauchbar.

echo "→ Herkunft prüfen"
php -r '
    $lock = json_decode(file_get_contents("composer.lock"), true);
    $paket = null;
    foreach ($lock["packages"] as $p) {
        if ($p["name"] === "areanet/contentfly") { $paket = $p; }
    }
    if ($paket === null) {
        fwrite(STDERR, "✗ areanet/contentfly steht nicht im Lock.\n");
        exit(1);
    }
    $version = $paket["version"];
    $quelle  = $paket["source"]["url"] ?? "";
    printf("    Version  %s\n    Quelle   %s\n", $version, $quelle);

    if (str_starts_with($version, "dev-")) {
        fwrite(STDERR, "✗ Bezogen wurde \"".$version."\" — also KEIN Tag.\n");
        fwrite(STDERR, "  Composer hat die Tags nicht gesehen. Der häufigste Grund: Die composer.json\n");
        fwrite(STDERR, "  des Pakets deklariert wieder ein \"version\"-Feld; dann verwirft Composer jeden\n");
        fwrite(STDERR, "  Tag, der anders heisst — wortlos. Siehe 011-002-0003.\n");
        exit(1);
    }
    if ($quelle === "" || $quelle[0] === "/" || str_starts_with($quelle, "..")) {
        fwrite(STDERR, "✗ Die Quelle ist ein Pfad: ".$quelle."\n");
        fwrite(STDERR, "  Dann lief die Prüfung im Baum und beweist nichts über den Bezug von aussen.\n");
        exit(1);
    }
'
echo "  ✓ getaggte Version aus einem entfernten Repository"

# ── 4. Installieren und antworten lassen ───────────────────────────────────────────────

schritt "Contentfly installieren" \
    php bin/console.php appcms:install -n \
        --db-host="$CONTENTFLY_TEST_DB_HOST" \
        --db-port="$CONTENTFLY_TEST_DB_PORT" \
        --db-name="$DB_NAME" \
        --db-user="$CONTENTFLY_TEST_DB_USER" \
        --db-pass="$CONTENTFLY_TEST_DB_PASSWORD" \
        --db-strategy=guid \
        --admin-password="bezugsweg-probe"

APP_ENV=production APP_DEBUG=0 php -d display_errors=Off -S "$ADRESSE" index.php > "$PROJEKT/server.log" 2>&1 &
SERVER_PID=$!

echo "→ Warte auf den Server"
i=0
until php -r '$r = @file_get_contents("http://'"$ADRESSE"'/api/config"); exit($r !== false && json_decode($r, true) !== null ? 0 : 1);' 2>/dev/null; do
    i=$((i + 1))
    if [ "$i" -ge 30 ]; then
        echo "✗ Der Server des Probe-Projekts antwortet nicht." >&2
        cat "$PROJEKT/server.log" >&2 || true
        exit 1
    fi
    sleep 1
done
echo "  ✓ nach ${i}s"

# ── 5. Die Antwort muss die Form aus Epic 011 haben ────────────────────────────────────
#
# Nicht nur "es antwortet": Wer das Paket bezieht, bekommt die API, die dieses Release
# zusichert — `data`, `errors`, `meta`. Ein Paket, das antwortet, aber in alter Form, wäre
# ein falscher Stand im Paket-Repository und hier nicht zu sehen, wenn nur der Statuscode
# zählte.

echo "→ Antwortform prüfen"
php -r '
    $roh = file_get_contents("http://'"$ADRESSE"'/api/config");
    $body = json_decode($roh, true);
    $ist  = array_keys($body);
    if ($ist !== array("data", "errors", "meta")) {
        fwrite(STDERR, "✗ Die Antwort hat die Form ".implode(", ", $ist)."; erwartet data, errors, meta.\n");
        fwrite(STDERR, "  Das bezogene Paket ist nicht der Stand, den dieses Release zusichert.\n");
        exit(1);
    }
    printf("  ✓ data / errors / meta — Version %s\n", $body["meta"]["version"]);
'

echo "✓ Der Bezugsweg trägt: Ein Projekt kann Contentfly ohne Kenntnis dieses Arbeitsverzeichnisses aufsetzen."
