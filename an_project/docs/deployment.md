<!-- PURPOSE: Umgebungen, CI/CD-Pipeline und Release-Prozess. Das lokale Setup nach dem Checkout steht im runbook.md, nicht hier. -->

# Deployment

## Aus diesem Repo wird nichts produktiv deployt

Dieses Repo ist die Werkbank für das Update des Frameworks (siehe *Scope* in
`an_project/project-description.md`). Es gibt hier keine Produktivumgebung, kein Rollout und
keine Ausfallzeit zu schützen. „Deployment" heißt in diesem Projekt: **Wie eine neue
Framework-Version an Bestandsprojekte ausgeliefert wird** — und wie diese darauf migrieren.

## Abhängigkeiten: Composer als Quelle

**Entschieden am 2026-09-04, hergestellt am 2026-09-09 mit Story `006-003`.** Composer ist die
einzige Quelle der Wahrheit für Abhängigkeiten.

- Im Repo liegen `composer.json` und `composer.lock` — **kein `vendor/`**. Beide Bäume sind seit
  `006-003-0001` aus dem Index gelöst (11 208 Dateien) und werden von `.gitignore` gefasst.
- Wo ein Zielsystem kein Composer hat, wird der `vendor/`-Baum in der Pipeline gebaut
  (`composer install --no-dev --optimize-autoloader`) und als Teil des Deployment-Artefakts
  ausgeliefert. In `006-003-0002` gegen einen frischen Klon geprüft: **49 Pakete, 2 694 Dateien,
  22 MB**, Console und HTTP booten daraus.
- `composer audit --locked` läuft als **blockierendes** CI-Gate gegen den Lock (Story `006-005`).
  Was es prüft und was bei einem Fund zu tun ist, steht unten unter *Die Gates*.

**Was das für jeden Checkout heisst:** Ohne `composer install` ist er nicht lauffähig. Der
Ablauf steht in `an_project/docs/runbook.md`, Schritt 1.

> **Offen, und ein Blocker für die Pipeline:** Das CI-Image `php:8.3-cli` kann `composer install`
> heute nicht ausführen — es hat weder die `zip`-Extension noch `unzip`, `7z` oder `git`.
> Festgehalten in Task `000-000-0021`.

Der committete `vendor/`-Baum von früher wäre **kein** gültiger Ersatz für den gebauten gewesen:
kein Manifest, kein Lock, kein Upgrade-Pfad, und 27 von 78 Paketen lagen als `source` ohne
`.git` (siehe `an_project/docs/technical.md`).

## Auslieferung an Bestandsprojekte

Wie Projekte auf die neue Version kommen, ist Epic `007-000-0000` — Migrationspfad, Upgrade-Doku
und Werkzeuge. Bis dahin offen:

- Wird das Framework künftig als **Composer-Paket** (`areanet/contentfly`) bezogen statt als
  kopierter `lib/`-Baum? Das ist die naheliegende Antwort auf „migrierbar" und sollte in 007
  entschieden werden.
- Welche PHP-Version bringen die Bestandsprojekte mit? Zielplattform ist PHP 8.5 — das ist die
  Untergrenze, die ein migrierendes Projekt erreichen muss.

## Umgebungen

Zwei, und keine davon produktiv:

- **Lokal** — Datenbank aus `docker-compose.yml`, PHP von der Maschine. Der Ablauf steht in
  `an_project/docs/runbook.md`.
- **CI** — `.github/workflows/pipeline.yml`, siehe unten.

## Welcher Config-Block gilt — `CONTENTFLY_CONFIG`

**Seit `015-000-0017` entscheidet das Deployment, nicht der Aufrufer.**

`custom/config.php` kann mehrere Blöcke definieren: einen `default` und je einen pro Host. Welcher
Block gilt, kam bis dahin aus `$_SERVER['SERVER_NAME']` — und das ist unter Apaches Vorgabe
`UseCanonicalName Off` sowie unter dem eingebauten PHP-Server **der `Host`-Header des Clients**.
Wer den Header setzte, wählte damit den ganzen Block: `APP_DEBUG`, `APP_HTTP_AUTH_*`,
`APP_FORCE_SSL`, `DB_*`, `SECURITY_*`. Ein unbekannter Host fiel still auf `default` — nach dem
dokumentierten Muster der lockere Entwicklungsblock.

| | |
|---|---|
| Variable | `CONTENTFLY_CONFIG` |
| nötig | **ja**, sobald `custom/config.php` ausser `default` weitere Blöcke definiert |
| Wert | der Name eines definierten Blocks, genau wie in `new Config('…')` |
| gelesen | einmal beim Start, aus `$_ENV`, sonst `getenv()` |

**Eine Installation mit nur einem `default`-Block braucht nichts zu tun** — dazu gehört die
mitgelieferte Vorlage. Es gibt nur einen Block und damit nichts zu entscheiden.

**Fail closed, in beide Richtungen.** Ein Name, der auf keinen Block passt, bricht den Start ab —
er fällt **nicht** mehr auf `default` zurück. Und ein fehlender Name bricht ebenfalls ab, sobald
Host-Blöcke existieren: Genau dieser Fall wäre sonst unsichtbar, die Instanz liefe und antwortete
nur aus dem falschen Block.

Setzen, je nach Betriebsart:

```apache
# Apache, mod_php oder php-fpm über SetEnv
SetEnv CONTENTFLY_CONFIG www.example.com
```

```ini
; php-fpm Pool
env[CONTENTFLY_CONFIG] = www.example.com
```

```sh
# Console — dieselbe Regel gilt, bin/console.php geht durch denselben Start
CONTENTFLY_CONFIG=www.example.com php bin/console.php appcms:…
```

**Solange irgendwo noch über den Host gewählt wird**, gehört zusätzlich in die Apache-Konfiguration:

```apache
UseCanonicalName On
ServerName www.example.com
```

Damit ist `SERVER_NAME` der konfigurierte Name und nicht mehr der Header des Clients. Das
Framework liest `SERVER_NAME` seit `015-000-0017` nicht mehr; die Zeile bleibt hier, weil
Projektcode und Reverse-Proxy-Regeln es weiterhin tun können.

## Wo das Repository liegt

**Seit `011-002-0001` (2026-09-16) auf GitHub:**
`git@github.com:area-net-gmbh/contentfly-framework.git`, privat im Company-Account. Die
Begründung steht in `architecture.md` unter *Key decisions* — kurz: Ein Zugang für eine externe
Security-Prüfung lässt sich dort vergeben und wieder entziehen, auf einem internen GitLab nicht.

Das alte Remote `gitlab.in.area-net.de` ist in diesem Klon unter dem Namen `gitlab` erhalten und
wird abgeschaltet, sobald die Pipeline auf GitHub einmal grün gelaufen ist. Bis dahin ist es die
einzige Stelle, an der die Prüfungen nachweislich laufen.

## Die Pipeline

**Angelegt am 2026-09-08 mit Story `008-005`** als GitLab CI — damals, weil der Remote GitLab war.
**Seit `011-002-0002` (2026-09-16) GitHub Actions**, `.github/workflows/pipeline.yml`. Umgeschrieben
ist das Gerüst; die Schritte stehen unverändert in `tools/ci/*.sh`.

**Sie läuft bei Push auf `master` und bei jedem Pull Request** — nicht mehr bei jedem Push auf
jeden Branch, wie die GitLab-Fassung es tat: Das prüfte auch Zwischenstände, die noch gar nicht
grün sein sollten. `workflow_dispatch` erlaubt zusätzlich den Start von Hand.

**Und seit `000-000-0112` (2026-12-17) auf `merge_group`** — dem Merge-Kandidaten der Merge
Queue. Das ist der Auslöser, der die drei Checks gegen eine äussere Quelle im Moment des Mergens
noch einmal fährt; Begründung und Vorher/Nachher-Stand des Rulesets in ADR 0001, die Regel im
Alltag in `git.md`. **Die Reihenfolge beim Einschalten war nicht beliebig:** Der Auslöser musste
auf `master` liegen, *bevor* die Regel `merge_queue` gesetzt wurde — andersherum landet jeder
Pull Request in einer Warteschlange, deren erforderliche Checks nie berichten, auch der, der den
Auslöser nachliefern würde.

**Und seit `000-000-0055` täglich um 06:00 UTC** — seit `000-000-0112` mit **drei** Checks statt
nur `check-audit`; siehe *Die Gates*, Abschnitt *Das Sicherheits-Gate läuft auch ohne Commit*.

| Job | Stage | Was er tut |
|---|---|---|
| `check-template-config` | — | Verhindert, dass eine installierte `custom/config.php` in die Historie gerät |
| `check-lock-format` | — | Prüft, ob `composer.lock` von einer zu alten Composer-Version zurückgestuft wurde — **blockierend seit `000-000-0106`** |
| `check-audit` | — | `composer audit --locked` gegen die Ausnahmeliste — **blockierend** |
| `check-phpstan` | — | Statische Analyse gegen die Ausnahmeliste — **blockierend seit `009-003-0003`** |
| `bezugsweg` | — | Setzt ein Projekt ausserhalb des Repos auf und bezieht das Paket von aussen — **blockierend seit `011-002-0004`** |
| `test (8.3)` | Matrix | Beide Testsuiten gegen eine frisch installierte Instanz — **pflicht** |
| `test (8.4)` | Matrix | Derselbe Lauf auf PHP 8.4 — **blockierend seit `010-003-0003`** |
| `test (8.5)` | Matrix | Derselbe Lauf auf der Zielplattform PHP 8.5 — **blockierend seit `000-000-0096`** |
| `melden` | — | Macht aus einem roten Zeitplan-Lauf ein Issue und schliesst es wieder — **kein Check**, siehe *Ein roter Zeitplan-Lauf meldet sich* |

**Der erste Lauf auf GitHub Actions war grün am 2026-09-17** — nach drei Anläufen, die zwei
echte Befunde zutage gefördert haben; beide stehen in `011-002-0002`.

**Der 8.4-Job war eine Frühwarnung und ist heute ein Gate.** Zielplattform ist PHP 8.5; was
hier rot wird, ist die Liste dessen, was auf dem Weg dorthin zu erledigen bleibt. Beim Anlegen
lief er grün, mit einer einzigen Deprecation aus Silex; eine zweite aus eigenem Code
(`Classes\Config::__construct()`) kam mit `000-000-0021` dazu. Beide sind weg, der Job ist grün,
und **er ist seit `010-003-0003` blockierend** — entschieden noch auf GitLab, wo er bis dahin
ein `allow_failure: true` trug. Dieses Dokument führte es bis `011-002-0002` als offene Frage,
obwohl die Pipeline sie längst getroffen hatte; der Kommentar in `pipeline.yml` sagt das seither
ausdrücklich.

**Seit `000-000-0096` läuft auch die Zielplattform PHP 8.5 — blockierend vom ersten Lauf an.**
Erhoben hat sie `000-000-0054`: Lock, Audit und Suite grün, das Gate rot an drei Aufrufen, die seit
PHP 8.0 bzw. 8.1 nichts mehr taten. Die sind gestrichen. 8.3 bleibt in der Matrix, solange das
Manifest `^8.3` zusagt.

### Was die Pipeline voraussetzt
- **Ein Runner mit Docker-Executor.** Ohne ihn funktionieren weder `image:` noch `services:`.
  Steht nur ein Shell-Runner zur Verfügung, muss der Job Datenbank und PHP selbst mitbringen —
  ein anderer Zuschnitt, keine kleine Änderung. **Auf GitHub Actions entfällt diese
  Voraussetzung:** Die Jobs laufen in `container:`/`services:` auf `ubuntu-latest`, ein eigener
  Runner wird nicht gebraucht.
- **`CONTENTFLY_TEST_ADMIN_PASS`** als Repository-Secret (Settings → Secrets and variables →
  Actions). Bewusst nicht in der YAML: Auch für eine flüchtige Datenbank gehört ein Passwort
  nicht ins Repo.
- **`master` ist geschützt** — seit 2026-09-18, über das Ruleset `master-schutz`
  (`000-000-0051`; hier stand bis dahin fälschlich der 17.09.). Ein direkter Push wird
  abgelehnt; **acht Checks** sind erforderlich — die sieben prüfenden Jobs dieser Tabelle, wobei
  `test` als Matrix über drei PHP-Versionen drei Checks beiträgt und `melden` keiner ist. (Hier
  stand bis `000-000-0112` „alle sechs Jobs dieser Tabelle"; die Zahl war schon vor
  `000-000-0106` falsch und die Tabelle führte `check-lock-format` gar nicht.) Die Regel gilt
  auch für Administratoren. Das ist die Voraussetzung, unter der die Pipeline überhaupt etwas
  zusichert: Vorher war sie eine Konvention, an der ein `git push origin master` vorbeischrieb.
  Die Einzelheiten und der Umgang mit `/done` stehen in `an_project/docs/git.md`, Abschnitt
  *Integration branch*.
- **`git` im Image** — seit `011-002-0002`. Nicht für Composer (dort kommen alle Pakete als
  `dist`), sondern für `tools/migration/inventory.php`: Es liest die git-Historie der
  Framework-Kopie eines Projekts. Die Begründung steht in `tools/ci/install-php-extensions.sh`.

## Eine Version herausgeben

**Seit `011-002-0003`.** Ein Tag `v*` auf `master` löst `.github/workflows/paket.yml` aus; der
Lauf löst `lib/contentfly` per `git subtree split` heraus und schiebt es nach
`area-net-gmbh/contentfly-framework-dist`, wo die `composer.json` dann in der **Wurzel** liegt —
die Bedingung, unter der Composer ein Paket überhaupt lesen kann.

**Der Ablauf:**

1. `lib/contentfly/composer.json` und `lib/contentfly/version.php` auf die neue Version setzen.
   Beide, nicht eine — `PackageManifestTest` hält sie zusammen.
2. Committen, nach `master` bringen, warten bis die Pipeline grün ist.
3. `git tag v<version> && git push origin v<version>`.

**Was dabei schiefgehen kann, und was der Lauf dagegen tut:**

| Fehler | was passiert |
|---|---|
| Tag und Manifest nennen verschiedene Versionen | **Abbruch vor dem Push.** Verglichen wird der Kern des Tags; ein Vorab-Zusatz wie `-rc1` ist erlaubt, ein abweichender Kern nicht. |
| Das Präfix verrutscht, die `composer.json` landet nicht in der Wurzel | **Abbruch**, mit einer Liste dessen, was stattdessen gefunden wurde |
| `tests/`, `an_project/` oder `tools/` geraten ins Paket | **Abbruch** — geprüft wird jeder der fünf Namen einzeln |
| Der Deploy Key fehlt oder darf nur lesen | Abbruch mit Meldung bzw. Fehlschlag beim Push; „Allow write access" ist das Häkchen, das dabei fehlt |
| Ein flacher Klon | `fetch-depth: 0` steht im Workflow — ohne volle Historie hat `subtree split` nichts zu spalten |

**Erproben, ohne etwas zu veröffentlichen:** *Actions → Paket veröffentlichen → Run workflow*,
mit einem Tag-Namen und angehaktem Trockenlauf. Der Split wird dann gebaut und geprüft, der Push
bleibt weg. Ein Tag lässt sich nur einmal richtig setzen — deshalb gibt es diesen Weg.

**Ein Vorab-Tag ist die sichere Vollprobe.** `v<version>-rc1` durchläuft alles bis zum Push, und
ein Projekt mit `^<version>` zieht ihn trotzdem nicht: Composer nimmt Vorab-Versionen bei
Standard-Stabilität nicht.

### Warum die Schritte in `tools/ci/` stehen
Eine Pipeline-Definition, deren Schritte man nur in der Pipeline ausprobieren kann, ist beim
Suchen eines Fehlers nutzlos. `install-php-extensions.sh` und `prepare-test-environment.sh`
laufen deshalb lokal in Docker mit demselben Aufruf — so wurde die Definition auch abgenommen,
bevor sie je in einem Runner lief.

Seit `000-000-0029` gilt das auch für den Composer-Bootstrap: Er stand dreimal wörtlich gleich
in der YAML und steht jetzt in `tools/ci/install-composer.sh`.

### Ein Schritt, der scheitert, sagt woran
**Eingeführt mit `000-000-0029`.** Jeder Schritt, der seine Ausgabe wegschiebt, läuft über
`schritt` aus `tools/ci/schritt.sh`:

```sh
. "$(dirname "$0")/schritt.sh"
schritt "gd konfigurieren" docker-php-ext-configure gd --with-freetype
```

Solange es gutgeht, steht eine Zeile im Log. Scheitert der Befehl, kommen der Name des
Schritts, der Exit-Code und die **letzten 40 Zeilen** seiner Ausgabe dazu
(`CONTENTFLY_CI_LOGZEILEN` verstellt die Zahl), und das Skript endet mit demselben Code.

**Der Anlass** war `013-005-0004`: Ein Job brach mit Exit 2 und null Zeilen Ausgabe ab.
`composer install` verlangte `ext-ldap`, sagte das auch — nur schrieb der Schritt nach
`/tmp/i.log`, und `set -eu` beendete das Skript, bevor jemand die Datei ausgeben konnte.

**Die Umleitung bleibt.** Eine Pipeline, die jeden `apt-get`-Fortschritt ausgibt, liest
niemand — ein volles Log verdeckt den Fehler so zuverlässig wie ein leeres.

**Was still sein darf, steht in einem Test, nicht in einem Kommentar:**
`tests/Unit/Ci/CiStepsTest.php` fährt einen absichtlich scheiternden Schritt und prüft, dass
dessen Meldung zu sehen ist; danach prüft er, dass kein Schritt in `tools/ci/` an der Funktion
vorbei schweigt. Die Ausnahmen stehen dort mit Begründung — und eine Ausnahme, die nichts mehr
trifft, macht den Lauf rot. Dieselbe Regel wie bei den Gates aus `006-005`.

### Der Baum entsteht im Job
**Seit `006-002-0004`, und seit `006-003` ohne Rückfallebene.** PHPUnit liegt im
Root-`require-dev`, die Pipeline ruft `./vendor/bin/phpunit`. Die Vorsorge aus `008-005-0001` —
den Pfad als Variable an *einer* Stelle zu halten — hat sich ausgezahlt: Es war genau eine Zeile.

Der Job baut den Abhängigkeitsbaum selbst (`composer install`). Bis `006-003` lag daneben noch
der committete Baum im **alten** Stand ohne PHPUnit; der Installationsschritt überschrieb ihn.
Jetzt ist er weg, und der Schritt ist die einzige Quelle.

Was das kostet, ist in `006-003-0002` im Pipeline-Image gemessen:

| Schritt | Dauer |
|---|---|
| `tools/ci/install-php-extensions.sh` | 14 s |
| Composer selbst installieren | 1 s |
| `composer install --prefer-dist`, kalter Cache | **5 s** |

Der Installationsschritt ist der kleinste Posten. Ein Composer-Cache in der Pipeline lohnt an
dieser Stelle nicht — was der Lauf kostet, kostet das Herrichten des Images.

> **Erledigt mit `000-000-0021`.** Der Schritt lief eine Zeit lang gar nicht: `php:8.3-cli` hat
> weder die `zip`-Extension noch `unzip`, `7z` oder `git`, und `install-php-extensions.sh` baute
> nur `pdo_mysql` und `gd` — damit waren beide Wege zu. Der Bruch entstand mit `006-002-0004`
> und fiel erst in `006-003-0002` auf, weil dort das Image zum ersten Mal seit `008-005-0001`
> wieder von Null gefahren wurde. `unzip` gehört seitdem zum Skript; `git` bewusst nicht, die
> Begründung steht dort.

## Schema-Änderungen ausrollen

```sh
php bin/console.php appcms:schema:update            # zeigt die Anweisungen, ändert nichts
php bin/console.php appcms:schema:update --force    # wendet sie an
```

**Immer erst ohne `--force`.** `updateSchema()` wendet unter ORM 3 den vollen Diff an; ein Mapping,
das nicht vollständig geladen ist, erzeugt `DROP TABLE` für alles, was es nicht kennt.

**Der anonyme Notfallpfad ist seit `015-000-0019` weg.** `POST /system/do
{"method":"updateDatabase"}` liess davor bei kaputtem Schema **ohne Benutzer und ohne
Admin-Prüfung** durch — das Zeitfenster zwischen einem Deploy, der das Mapping ändert, und der
Migration war damit für jeden offen, der den Port erreicht. Der Endpunkt bleibt, für Admins; die
Reparatur eines kaputten Schemas läuft über die Console.

## Der Cache beim Deployment

**Beide Doctrine-Caches müssen beim Ausrollen geleert werden.** Das war vorher nur zur Hälfte
wahr und ist es seit `010-002` ganz.

| Cache | Ort bei `APP_CACHE_DRIVER = 'filesystem'` | Inhalt |
|---|---|---|
| Abfrage | `data/cache/query` | übersetzte DQL |
| Metadaten | `data/cache/metadata` | die Zuordnung Entity → Tabelle |
| Proxies | `data/cache/proxies/<Kennung>` | Doctrines Proxy-Klassen, je Version von `areanet/contentfly` und `doctrine/orm` (`000-000-0049`); der frühere Ort `data/cache/doctrine` darf gelöscht werden |

**Warum es jetzt zählt:** Bis `010-002-0005` hat der Metadaten-Cache **nie gegriffen**. Der
Bootstrap setzte ihn auf der Konfiguration, nachdem der EntityManager schon gebaut war — und
`EntityManager::__construct()` liest ihn genau einmal. Wer eine Entity änderte, bekam die
Änderung sofort, weil die Metadaten bei jedem Request neu gelesen wurden. **Das ist vorbei.**
Ein Deployment, das den Cache stehen lässt, arbeitet danach gegen die alte Zuordnung.

Ausserdem hat sich mit `010-002-0001` das **Format** geändert — Symfonys Adapter statt
`doctrine/cache`. Alte Dateien werden weder gelesen noch aufgeräumt.

**Beim Sprung auf ORM 3 war das Leeren keine Empfehlung, sondern die Bedingung.** Ein
Metadaten-Cache aus ORM 2 wird von ORM 3 gelesen und liefert Unsinn — der Fehler lautet
`TypeRegistry::get(): Argument #1 ($name) must be of type string, null given` und zeigt nirgends
auf den Cache. 191 von 268 Tests standen rot; nach dem Leeren drei.

*Zwei Wege, den Cache zu räumen:* Die Verzeichnisse löschen, oder `POST /system/do` mit
`method=flushSchemaCache` aufrufen. Der Endpunkt leert beide Caches und die Datei
`data/cache/schema.cache`.

Im **Debug-Modus** und auf der **Konsole** ist kein Cache aktiv — dort soll niemand gegen
veraltete Metadaten arbeiten. Das gilt unverändert und ist der Grund, warum `appcms:install`
nichts in die Cache-Verzeichnisse schreibt.

## Verschlüsselte Felder umschlüsseln

Betrifft nur Projekte, die Felder mit `#[PIM\Config(encoded: true)]` haben. **Das Framework
selbst hat keines** — ein Lauf hier meldet folgerichtig, dass es nichts zu tun gibt.

Seit `010-004-0002` schreibt das Framework XChaCha20-Poly1305 und liest beide Formate. Ein
Bestandswert bleibt also lesbar und wird beim nächsten Schreiben nebenbei umgestellt. Wer nicht
warten will, bis jeder Datensatz einmal angefasst wurde, lässt den Befehl laufen.

**Der Ablauf, in dieser Reihenfolge:**

1. **Sicherung der Datenbank anlegen.** Das ist der Rückweg, und es ist der einzige — ein
   umgeschlüsselter Wert lässt sich nicht zurückrechnen, ohne den alten Schlüssel erneut
   anzuwenden.
2. **Trockenlauf:** `php bin/console.php appcms:security:reencrypt --dry-run`. Er zählt je Feld,
   was er täte, und fasst nichts an.
3. **Echter Lauf:** derselbe Befehl ohne `--dry-run`. `--batch` setzt die Stapelgrösse, Vorgabe
   500 Zeilen.
4. **Zweiter Trockenlauf** als Prüfung: Er muss `0 re-encrypted` melden.

**Ein abgebrochener Lauf ist kein Schaden.** Jeder Stapel ist eine Transaktion, beide Formate
bleiben lesbar, und der Befehl überspringt, was schon umgestellt ist — ein erneuter Start macht
dort weiter, wo er aufgehört hat.

**Wofür die Sicherung wirklich da ist:** für den Fall, dass jemand mit dem falschen
`SECURITY_CIPHER_KEY` gelaufen ist. Dann sind die Werte nicht kaputt, aber mit einem Schlüssel
verschlüsselt, den niemand wollte. Der Befehl hält an, sobald sich ein Wert nicht entschlüsseln
lässt, und nennt genau diesen Verdacht.

## JWT: was ein Token trägt und wie ein Schlüssel gewechselt wird

Betrifft Projekte, die mit `tokenType: "jwt"` anmelden. **Ohne diese Angabe gibt der Login
weiterhin ein opaques Token aus, und nichts davon ist nötig.**

### Die Umgebungsvariablen

| Variable | nötig | Wert |
|---|---|---|
| `SECURITY_JWT_SECRET` | ja, sobald JWT ausgestellt werden | mindestens 32 Byte |
| `SECURITY_JWT_KEY_ID` | nein, Vorgabe `k1` | ein Name, kein Geheimnis |
| `SECURITY_JWT_SECRET_PREVIOUS` | nur während eines Wechsels | der bisherige Schlüssel |
| `SECURITY_JWT_KEY_ID_PREVIOUS` | nur während eines Wechsels | dessen Name |

Dazu `SECURITY_JWT_TTL` in der Konfiguration — die Lebensdauer eines Access-JWT in Sekunden,
Vorgabe 900.

**Kein Standardwert für das Geheimnis, mit Absicht.** Ein im Repository hinterlegter Schlüssel
ist kein Schlüssel: Jede Installation, die vergisst ihn zu setzen, signierte dann mit einem
öffentlich bekannten Wert — und niemand merkt es, weil alles funktioniert. Ohne Wert verweigert
der Login die Ausstellung und der Prüfzweig jeden Token.

**Mindestens 32 Byte:** `firebase/php-jwt` weist für HS256 kürzere Schlüssel ab, schon beim
Signieren. Ein brauchbarer Wert entsteht mit

```sh
php -r "echo bin2hex(random_bytes(32));"
```

### Was im Token steht

Fünf Claims, und die Liste steht in `Classes/Security/JwtAccessToken::CLAIMS`:

| Claim | trägt |
|---|---|
| `sub` | die Kennung des Benutzers |
| `iss` | den Ausgeber (`contentfly`) |
| `iat` | den Ausstellungszeitpunkt |
| `exp` | den Ablauf |
| `jti` | die Kennung dieses einen Tokens, für den Widerruf |

**Was bewusst nicht drinsteht: Rollen, Gruppen, Berechtigungen.** Sie können sich ändern,
während der Token gilt; stünden sie darin, wirkte eine Rechteänderung erst nach dessen Ablauf.
Der Benutzer wird deshalb bei jedem Request aus `pim_user` geladen — eine Abfrage, für die der
Schreibzugriff auf `pim_token` entfällt.

Ein Token ist **nicht** vertraulich in dem Sinn, dass sein Inhalt geheim wäre: Die Nutzlast ist
base64, nicht verschlüsselt. Wer sie liest, sieht Kennung und Zeiten. Geschützt ist die
**Unveränderbarkeit**, nicht der Inhalt.

### Einen Schlüssel wechseln

Der Grund, warum es überhaupt geht: Ein Signaturgeheimnis, dessen Wechsel alle Sitzungen
beendet, wird nicht gewechselt — und damit ist ein Leak dauerhaft.

1. **Neuen Schlüssel erzeugen** (Befehl oben).
2. **Umhängen, in einem Schritt:** bisheriges `SECURITY_JWT_SECRET` nach
   `SECURITY_JWT_SECRET_PREVIOUS`, bisheriges `SECURITY_JWT_KEY_ID` nach
   `SECURITY_JWT_KEY_ID_PREVIOUS`, den neuen Wert nach `SECURITY_JWT_SECRET` und eine **neue**
   Kennung nach `SECURITY_JWT_KEY_ID`.
3. **Anwendung neu laden.** Ab jetzt wird mit dem neuen signiert, angenommen werden beide.
   Niemand muss sich neu anmelden.
4. **`SECURITY_JWT_TTL` abwarten** — bei der Vorgabe 15 Minuten. Dann ist das längste noch mit
   dem alten Schlüssel ausgestellte Access-JWT abgelaufen.
5. **Die beiden `*_PREVIOUS`-Felder leeren** und noch einmal neu laden.

**Die beiden Kennungen müssen sich unterscheiden.** Die Anwendung weist zwei gleiche mit einer
Meldung ab, statt stillschweigend nur einen der beiden Schlüssel zu akzeptieren — mitten in
einem Wechsel wäre das der schlechteste Zeitpunkt für eine stille Überraschung. Dieselbe Meldung
kommt, wenn ein vorheriger Schlüssel ohne Kennung dasteht.

### Abmelden und Widerrufen

`GET /auth/logout` setzt die `jti` des vorgezeigten Access-JWT bis zu dessen `exp` auf die
Sperrliste (`pim_revoked_token`) und löscht das **mitgeschickte** Refresh-Token. Der Client
schickt es als Parameter `refreshToken` mit; ohne ihn wird nur das Access-JWT gesperrt, und die
Refresh-Zeile verfällt über ihr eigenes Zeitlimit.

**Die Sperrliste braucht keine Pflege ausser dem Aufräumlauf.** Ein Eintrag ist gegenstandslos,
sobald das Token ohnehin abgelaufen wäre; `php bin/console.php appcms:token:cleanup` räumt ihn
mit den abgelaufenen Anmeldetoken weg — derselbe Befehl, kein zweiter.

**Eine Benutzersperrung braucht die Liste nicht.** Sie wirkt sofort, weil der Benutzer bei jedem
Request geladen wird und ein inaktiver abgewiesen wird.

## Die Gates

Vier Prüfungen, verankert mit Story `006-005`. **Inzwischen blockieren alle vier** — jede
einzeln eingelöst, nicht gesammelt umgeschaltet:

| Prüfung | prüft | blockiert | wo |
|---|---|---|---|
| `composer audit --locked` | den Lock gegen die Advisory-Datenbank | **ja** | `tools/ci/audit.sh` |
| abgelaufene Audit-Ausnahmen | ob jede Ausnahme noch greift | **ja** | `tools/ci/audit-ausnahmen-pruefen.sh` |
| Deprecations zur Laufzeit | das Serverlog nach dem Testlauf | **ja**, auf 8.3, 8.4 **und** 8.5 | `tools/ci/deprecations-pruefen.sh` |
| PHPStan | deprecated APIs ohne Ausführung | **ja seit `009-003-0003`** | `phpstan.neon.dist` |

> **Diese Tabelle stand bis `000-000-0055` auf einem älteren Stand** — sie führte PHPStan als
> `allow_failure` und die Deprecations auf 8.4 als „melden". Beides war seit Epic `009` bzw.
> `010` überholt. Wer eine Gate-Tabelle liest, prüft nicht nach; deshalb steht hier jetzt, was
> `pipeline.yml` tatsächlich tut.

### Das Sicherheits-Gate läuft auch ohne Commit

**Seit `000-000-0055` täglich um 06:00 UTC** (`schedule: cron` in `pipeline.yml`). **Seit
`000-000-0112` laufen dort drei Checks statt einem:** `check: composer audit`,
`check: Lock-Format` und `check: Bezugsweg von aussen`. Übersprungen bleiben
`check-template-config`, `check-phpstan` und `test` (`if: github.event_name != 'schedule'`) —
als *Checks* gezählt fünf von acht.

**Der Grund ist der Unterschied zwischen den beiden Seiten einer Audit-Prüfung:** Der Lock
ändert sich nur durch einen Commit, die Advisory-Datenbank, gegen die er geprüft wird, ändert
sich täglich. Ein Auslöser am Commit deckt deshalb genau den Fall nicht ab, der am
wahrscheinlichsten ist — eine Lücke, die in einem Paket veröffentlicht wird, an dem niemand
arbeitet.

**Derselbe Gedanke trägt für zwei weitere Checks, und das stand hier bis `000-000-0112`
falsch.** Hier hiess es, im Zeitplan gehe es „nur um den Lock", und `check: Bezugsweg von
aussen` war ausgenommen. Die Folge war messbar: Vom 04. bis zum 09.12.2026 war das
**veröffentlichte** Paket nicht mehr installierbar, vier rote Zeitplan-Läufe meldeten in dieser
Zeit den Lock, und **kein einziger, dass das Produkt nicht mehr auslieferbar ist**. Gesehen hat
es erst PR #134. Die Abgrenzung, welche Checks überhaupt verfallen können, steht in
`an_project/docs/git.md`, Abschnitt *Frische Ergebnisse*.

### Ein Gate am eigenen Artefakt kann seine eigene Reparatur blockieren

**Festgehalten mit `000-000-0117`.** `check: Bezugsweg von aussen` ist das einzige Gate, dessen
Ergebnis zur Hälfte **ausserhalb** dieses Baums entsteht, und zwar in einem Artefakt, das dieses
Projekt selbst herausgegeben hat: Es installiert `areanet/contentfly` aus
`contentfly-framework-dist` in ein frisches Projekt und fährt es an. Daraus folgt eine Lage, die
kein anderes Gate hat.

**Am 2026-12-09 war dieses Repository für keinen Pull Request merge-fähig.** Nicht wegen einer
Änderung, sondern weil das veröffentlichte `v2.5.1` nicht mehr auflösbar war (`phpmailer ^6.10`,
Advisories seit dem 04.12.). Grün wird der Check erst mit einem neuen Tag auf dist — der Tag
braucht den Fix auf `master`, der Merge braucht alle acht Pflicht-Checks. Der Kreis ist
geschlossen, und Arbeit an einem Branch öffnet ihn nicht.

**Der Check bleibt trotzdem erforderlich** (ADR 0002). Er ist eine **Kreuzprobe**: Das Paket kommt
von aussen, das Projekt drumherum aber aus dem Checkout (`bin`, `custom`, `data`, `index.php`,
`plugins`, `.htaccess` — die Liste steht in `tools/ci/bezugsweg-pruefen.sh`). Eine Änderung an
diesen Pfaden kann ihn rot machen, und **kein anderer Check sieht das**: Die Suite läuft gegen das
`path`-Repository im Baum. Ihn zu verschieben hiesse, diese Deckung aufzugeben.

**Seit `000-000-0119` trennt der Job die beiden Hälften selbst.** Eine Auflösungsprobe läuft dem
Bezug voran und fasst keine Datei aus dem Checkout an; ist das veröffentlichte Paket daraus nicht
auflösbar, endet das Skript mit **75** und der Job wertet diesen einen Code als bestanden; gemeldet
wird im eigenen, nicht erforderlichen Job `bezugsweg-melden`, weil der Gate-Job im PHP-Container
kein `gh` hat und vor allem **kein Token** haben soll (`000-000-0087`). Blockierend bleibt alles andere, der Netzfall eingeschlossen: Dieses Gate
fällt im Zweifel zu, nicht auf. Die Unterscheidung hängt an Composers
`ERROR_DEPENDENCY_RESOLUTION_FAILED` (2) gegen `ERROR_GENERIC_FAILURE` (1), also an benannten
Konstanten und nicht an Meldungstexten; `tests/Unit/Ci/BezugswegExitCodesTest.php` nagelt die
Zuordnung und die beiden Eingaben der Probe fest. Die Tabelle dazu steht in
`an_project/docs/git.md`, Abschnitt *Der Job trennt seine Hälften selbst*.

**Der Notausgang bleibt für den Rest** — `an_project/docs/git.md`, Abschnitt *Der Notausgang — und
er hat ein Ende*: welche eine Zeile im Ruleset geändert wird, warum nicht über `bypass_actors`, wie
das Zurückstellen belegt wird — und dass eine Regeländerung ohne festgehaltenes Ende eine dauerhaft
offene Regel ist. Hier steht nur, **warum** es diese Lage gibt; die Schritte stehen einmal, und
zwar dort.

### Ein roter Zeitplan-Lauf meldet sich

**Seit `000-000-0112`**, Job `melden` in `pipeline.yml`, Logik in
`tools/ci/zeitplan-melden.sh`.

**Warum es ihn gibt.** Der Zeitplan-Lauf hat zweimal genau getan, wofür er gebaut wurde, und
beide Male hat es niemanden erreicht: sechs rote Läufe vom 05.–10.11.2026 (gefunden am 11.11.
von Hand, bei der Vorbereitung eines unverwandten Releases — und dazwischen wurde PR #120
gemergt) und vier vom 05.–08.12.2026 (aufgegriffen am 09.12., wieder von Hand). GitHub schickt
bei einem fehlgeschlagenen Zeitplan-Lauf zwar eine E-Mail, aber nur an das Konto, das die
Workflow-Datei zuletzt geändert hat — nicht konfigurierbar, für das Team nicht sichtbar, und
gemessen am Ergebnis zweimal nicht angekommen.

**Was er tut.** Ein roter Lauf öffnet **ein** Issue mit der Markierung `zeitplan-rot`; jeder
weitere rote Lauf hängt einen Kommentar an, statt ein zweites Issue zu öffnen. Ein grüner Lauf
kommentiert und **schliesst** es. Offen heisst damit „noch rot", und genau das ist die Regel aus
`git.md`: Solange ein solches Issue offen ist, wird nicht gemergt.

**Warum ein Issue und keine E-Mail:** kein Secret, kein externer Dienst, keine Adressliste, die
veraltet — und ein Zustand. Zehn Mails sagen nicht, ob das Problem noch besteht; ein offenes
Issue schon.

**Warum ein Issue und nicht zehn:** Eine Liste unbearbeiteter Bot-Issues ist schlimmer als
keine, sie trainiert das Wegklicken. Dieselbe Überlegung, aus der `.github/dependabot.yml` seine
Pull Requests gruppiert.

`workflow_dispatch` löst den Job ebenfalls aus — absichtlich: Ein Meldeweg, der zum ersten Mal
im Ernstfall läuft, ist keiner.

**Dazu, aus derselben Entscheidung:** Dependabot (`.github/dependabot.yml`, wöchentlich und
gruppiert, für Composer **und** GitHub Actions) und `SECURITY.md`.

> **Dependabot braucht seinen eigenen Secret-Speicher.** Ein Dependabot-Pull-Request bekommt die
> normalen Repository-Secrets **nicht** — GitHub fährt ihn mit einem eingeschränkten Token und
> reicht nur durch, was unter *Settings → Secrets and variables → **Dependabot*** liegt, einem
> anderen Reiter als *Actions*. Dort gehört `CONTENTFLY_TEST_ADMIN_PASS` hin, damit die
> Testjobs laufen. **`PAKET_REPO_DEPLOY_KEY` ausdrücklich nicht:** Der Job `bezugsweg` wird bei
> Dependabot stattdessen übersprungen — er bezieht das *veröffentlichte* Paket und wird von
> einem Bump im lokalen Lock gar nicht berührt. Gefunden an PR `#13` am 2026-09-17, der daran
> scheiterte.

#### Der passive Weg ist für dieses Projekt kein Netz — gemessen, nicht vermutet

**Hier stand bis `000-000-0112`:** „Die beiden Wege ergänzen sich statt sich zu ersetzen —
Dependabot benachrichtigt passiv aus GitHubs Datenbank, `composer audit` prüft aktiv gegen die
von FriendsOfPHP, die im PHP-Umfeld oft früher dran ist." **Das ist zu freundlich formuliert.**

Erhoben am 2026-12-17 über die GitHub-API:

| Gemessen | Ergebnis |
|---|---|
| Dependabot-Alerts, **alle** Zustände (`open`, `fixed`, `dismissed`, `auto_dismissed`) | **0** — für dieses Repository hat Dependabot **noch nie** einen Alert erhoben |
| `vulnerability-alerts` | aktiviert (HTTP 204) |
| `security_and_analysis.dependabot_security_updates` | `enabled` |
| `automated-security-fixes` | `{"enabled":true,"paused":false}` |
| Dependency Graph | 106 Pakete, davon **43 `symfony/*`** mit konkreter Lock-Version (`pkg:composer/symfony/http-foundation@7.4.27`) |

**Es ist also nichts falsch eingestellt.** Die Ursache sind zwei verschiedene Datenbanken:
`composer audit` liest die Advisories von **Packagist** (die Symfony selbst beliefert),
Dependabot-Alerts lesen die **GitHub Advisory Database** (GHSA). Stichprobe über vier CVEs aus
zwei Runden — `CVE-2026-133753`, `CVE-2026-134790` (04.11.) sowie `CVE-2026-149603`,
`CVE-2026-149632` (16.12.): **keines ist in GHSA**. Gegenprobe mit alten Kennungen
(`CVE-2020-5275`, `CVE-2024-50342`, `CVE-2017-16652`) liefert jeweils ein `reviewed` GHSA —
die Abfrage stimmt also. Der jüngste GHSA-Eintrag zu `symfony/http-foundation` stammt vom
**2026-10-27**.

**Folge für dieses Projekt:** Der „zweites Netz"-Gedanke aus `000-000-0055` trägt für
`symfony/*` nicht. Für die drei Runden vom 04.11., 04.12. und 16.12.2026 hätte Dependabot
strukturell keinen Security-PR öffnen können. **`composer audit` ist nicht die schnellere
Quelle, sondern die einzige** — und damit hängt an seiner Frische und an seinem Meldeweg mehr,
als die alte Formulierung vermuten liess. Genau deshalb gibt es `000-000-0112`.

Dependabot bleibt trotzdem eingeschaltet: Für Pakete, deren Advisories es nach GHSA schaffen,
kostet der zweite Weg nichts und meldet er früher.

Alle vier laufen mit demselben Aufruf lokal in Docker. Eine Pipeline-Definition, deren Schritte
man nur in der Pipeline ausprobieren kann, ist beim Suchen eines Fehlers nutzlos.

Die beiden Ausnahmelisten liegen getrennt, weil sie Verschiedenes ausnehmen:
`config.audit.ignore` in `composer.json` für die CVEs, `tools/ci/deprecations-ausnahmen.txt`
für die Deprecations. Beide werden nach demselben Muster geprüft — und in beiden macht ein
Eintrag, der nicht mehr greift, den Lauf rot.

### Wenn ein Gate anschlägt

**In dieser Reihenfolge fragen.** Wer gleich bei Frage 3 anfängt, schafft das Gate ab.

1. **Gibt es ein Release, das die Meldung behebt?** Dann Constraint anheben — und die
   Constraint-Kette aus `006-001-0003` gegenrechnen, bevor irgendetwas committet wird. Der
   Symfony-Deckel bei 4.4 ist mit Epic `009` gefallen; geblieben ist der von Doctrine —
   `doctrine/orm` 2.20 hält DBAL auf 3.x, und `doctrine/annotations` hängt am Metadaten-Weg.
   Wer daran vorbeigeht, bricht die Suite. Auflöser ist Epic `010`.
2. **Kein Release, aber ein Weg um die Nutzung herum?** Dann ist es ein Code-Ticket, kein
   Manifest-Ticket. Die drei `null`-Übergaben aus `000-000-0023` sind so ein Fall.
3. **Weder noch → Ausnahme.** Einzeln nach Kennung, **nie paketweise**, mit Begründung und dem
   Ticket oder Epic, das sie auflöst.

> **Eine Ausnahme ohne benannten Auflöser ist keine Ausnahme, sondern ein abgeschaltetes Gate.**

`symfony/http-foundation` als Ganzes auszunehmen wäre bequem und falsch: Es verschluckt auch
jede **künftige** Meldung dieses Pakets. Die CVE-Kennung ist die kleinste Einheit, die den Zweck
erfüllt; beim Deprecation-Gate ist es das Paar aus Datei und Meldung.

### Die Ausnahmen als Präzedenzfall — und wie sie verschwunden sind

Wer nur die Listen sieht, hält Ausnehmen für den Normalweg. Deshalb hier, wie es ausgegangen
ist. Als die Gates entstanden (`006-005`), standen neun Einträge in zwei Listen, **acht davon an
einer einzigen Ursache**: einem Stack, der bis zum Kernel-Tausch festlag. Genau so soll eine
Ausnahmeliste aussehen — mit einem benannten Auflöser, der sie als Ganzes räumt.

| Liste | Einträge damals | Ursache | heute |
|---|---|---|---|
| `config.audit.ignore` | 5 CVEs in `symfony/http-foundation`, `-routing`, `-validator` | Symfony 4.4 seit Nov 2023 EOL; jede Meldung betraf die **gesamte** 4.x-Linie | **0** — mit Epic `009` gefallen |
| `deprecations-ausnahmen.txt` | 1 aus `silex/silex` | `ReflectionParameter::getClass()`, deprecated seit PHP 8.0 | **0** — mit Epic `009` gefallen |
| `deprecations-ausnahmen.txt` | 3 aus eigenem Code | `null` an `strtolower()`, `explode()`, `method_exists()` | **0** — mit `000-000-0023` behoben |
| `phpstan.neon.dist` | — (später dazugekommen) | 31 Doctrine-Befunde über acht benannte Muster | **8 Muster**, Auflöser Epic `010` |

**Beide alten Listen sind leer, und das ist der Beleg für Regel 3:** Sie hätten sich nicht von
allein geleert. Jede Ausnahme, die nicht mehr greift, macht den Lauf rot — also musste sie beim
Auflösen mit entfernt werden, sonst wäre die Pipeline stehen geblieben.

**Der Audit-Schalter steht seit `010-003-0003` auf `--abandoned=fail`.** Von fünf abandoned
Paketen ist keines übrig:

| Paket | gefallen mit |
|---|---|
| `silex/silex`, `knplabs/console-service-provider`, `symfony/debug` | Epic `009` |
| `doctrine/annotations` | `010-001-0005` |
| `doctrine/cache` | `010-003-0002`, mit dem Sprung auf ORM 3 |

Damit ist ein abandoned Paket wieder eine Aussage statt einer Beschreibung des Altbestands.
Beide Richtungen sind im Pipeline-Image gemessen: Ist-Stand Exit 0, ein künstlich abandoned
Paket im Lock Exit 1 mit Nennung des Namens.

### Was die Gates heute melden

Gemessen am 2026-09-10, nach Epic `010`:

| | Stand |
|---|---|
| `composer audit --locked` | grün, **0 Meldungen, 0 ausgenommen, 0 abandoned**; Schalter auf `fail` |
| Deprecations auf PHP 8.3 | grün, **0 protokollierte Zeilen bei 0 Ausnahmen** |
| Deprecations auf PHP 8.4 | grün, **0 protokollierte Zeilen bei 0 Ausnahmen** |
| PHPStan | `[OK] No errors`, blockierend, **Level 2 seit `000-000-0108`** (vorher 0); Ausnahmen benannt statt Baseline |
| Suite auf PHP 8.3 | `OK (282 tests, 692 assertions)` |
| Suite auf PHP 8.4 | `OK (282 tests, 692 assertions)`, 0 übersprungen, Postausgang 0 Byte |
| `orm:validate-schema` | Datenbank **in sync**; ein Mapping-Fehler übrig (`000-000-0025`) |

**Die Pipeline hat kein `allow_failure` mehr.** Der PHP-8.4-Job ist mit `010-003-0003`
blockierend geworden — die Pipeline hatte die Bedingung selbst benannt („Ob der Job
blockierend werden kann, entscheidet ein Lauf auf 8.4"), und der Lauf liegt inzwischen dreimal
vor: mit Symfony 7.4 und ORM 2.20, mit ORM 3.7, und auf dem Endstand von Epic `010`.

**Dieser Abschnitt widersprach sich bis `011-002-0002` selbst.** Die Tabelle oben führte
`test:php8.4` mit „`allow_failure: true`" und nannte es „eine offene Entscheidung" — die Pipeline
hatte sie längst getroffen. Beim Umbau auf Actions ist die Tabelle nachgezogen worden; die
Entscheidung selbst ist keine neue.

### Das Lock-Format-Gate — und warum Composer in der CI nicht gepinnt ist

**Seit `000-000-0106`, erforderlicher Check seit 2026-09-29** prüft `check: Lock-Format`
(`tools/check-lock-format.sh`), ob
`composer.lock` von einer zu alten Composer-Version zurückgestuft wurde. Betroffen sind vier
Zeilen:

| Feld | erwartet | Rückstufung |
|---|---|---|
| `stability-flags` | `{}` | `[]` |
| `platform` | `{}` | `[]` |
| `platform-dev` | `{}` | `[]` |
| `plugin-api-version` | `"2.9.0"` oder neuer | `"2.6.0"` |

**Warum es das Gate gibt:** Viermal hat jemand dieselben vier Zeilen von Hand zurückgesetzt —
`000-000-0084`, `0091`, `0098`, `0105`. Die Ursache ist kein Composer-Fehler, sondern ein
Versions-Gefälle: Die Pipeline holt jeweils die neueste Composer-Version, eine Entwicklermaschine
kann Jahre zurückliegen (gemessen am 2026-09-29: lokal 2.6.6 von 2023, Lock von 2.9.x). Wer lokal
den Lock anfasst, stuft ihn zurück.

Funktional sind die Formen gleichwertig; der Schaden ist Diff-Rauschen. Aber ein Lock, den zwei
Composer-Versionen abwechselnd umschreiben, macht **jeden** Lock-Diff unlesbar — und genau dort
will man sehen, ob sich eine Abhängigkeit geändert hat. Bei `0105` standen die vier Formatzeilen
neben den drei, auf die es ankam (`content-hash`, `version`, `reference`).

**Composer wird in der CI bewusst NICHT auf eine Version gepinnt.** Entschieden mit
`000-000-0106`:

- Das Gate prüft **„`2.9.0` oder neuer"**, nicht Gleichheit. Vorwärtsbewegung ist erlaubt, nur
  die Rückstufung fällt auf — also genau der Fall, der viermal aufgetreten ist.
- Ein Pin fröre das Format ein und veraltete dann still. Dieselbe Klasse offener Frage wie die
  fehlende Prüfsumme beim Installer, die `tools/ci/install-composer.sh` ausdrücklich als
  ungelöst führt. Einen zweiten solchen Zettel wollten wir nicht.
- Ändert eine künftige Composer-Version das Format bewusst, wird das Gate beim ersten Pull
  Request rot, der den Lock anfasst — und dann **entscheidet jemand**, statt dass es passiert.

**Der Job braucht keine Umgebung:** kein Container, kein Composer, kein Netz. Er liest eine
Datei. Das ist Absicht — er soll auch dann etwas sagen können, wenn Composer selbst das Problem
ist.

## Die Suite ist die Abnahmegrundlage
Was ein roter Test beim Kernel-Tausch bedeutet, ist in `an_project/docs/technical.md`
festgelegt — einschliesslich der Liste dessen, was die Suite **nicht** abdeckt.
