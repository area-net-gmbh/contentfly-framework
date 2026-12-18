<!-- PURPOSE: Getroffene Entscheidungen in Klartext. Quelle: an_project/docs/adr/ — hier übersetzt, nicht kopiert. -->
---
title: Entscheidungen
stand: 2026-12-17
status: offen
---

# Entscheidungen

Warum das Projekt so gebaut ist, wie es gebaut ist. Die ausführlichen technischen Begründungen stehen in den Entscheidungsdokumenten des Projekts; hier steht die kurze Fassung.

## Getroffene Entscheidungen

<!-- ANNA: pro Zeile eine Entscheidung. „Warum" ohne Fachjargon — die Alternative und der Grund, warum sie es nicht wurde. -->

| Thema | Entscheidung | Warum so | Wann |
|---|---|---|---|
| Sicherheitsprüfungen vor dem Zusammenführen | Die Prüfungen laufen unmittelbar vor dem Zusammenführen einer Änderung noch einmal, nicht nur beim Einreichen. | Bekannt gewordene Sicherheitslücken erscheinen täglich. Eine Prüfung, die vor vier Tagen in Ordnung war, kann heute falsch sein — genau das ist im November einmal passiert. Die naheliegende Alternative (jede Änderung vorher auf den neuesten Stand bringen) wurde nachgemessen: Sie hätte den Fall nicht verhindert. Preis: rund fünf Minuten Wartezeit je Zusammenführung. | 17.12.2026 |
| Prüfung am ausgelieferten Paket | Die Prüfung, ob sich das ausgelieferte Paket in ein frisches Projekt einbauen lässt, bleibt verbindlich — eine Änderung kann ohne sie nicht übernommen werden. | Es ist die einzige Prüfung, die das ausgelieferte Paket zusammen mit dem Projektgerüst testet, so wie es bei einem neuen Projekt wirklich eingerichtet wird. Ohne sie bliebe diese Kombination ungeprüft, bis sie jemandem beim Aufsetzen auffällt. Die Prüfung misst zwei Dinge auf einmal: das ausgelieferte Paket und das Projektgerüst. Weil beides bisher zu einem einzigen Ergebnis zusammenfiel, konnte ein unbrauchbares Paket jede Änderung aufhalten — auch die, die es repariert hätte. Genau das ist am 09.12. passiert. Seit dem 17.12. prüft der Bauserver zuerst gesondert, ob sich das ausgelieferte Paket überhaupt noch einbauen lässt. Ist es das nicht, hält er die Arbeit nicht mehr auf, meldet den Mangel aber als offenen Vorgang, der sich erst wieder schliesst, wenn das Paket in Ordnung ist. Alles andere bremst weiterhin — auch eine gestörte Netzverbindung, denn im Zweifel wird nicht durchgewunken. In Kauf genommen: Ein unbrauchbar ausgeliefertes Paket macht jetzt weniger Lärm als ein Stillstand, und ein offener Vorgang lässt sich übersehen. | 17.12.2026 |
| Wie ein neues Projekt das Paket bezieht | Die Einrichtungsanleitung bekommt zwei zusätzliche Zeilen: Das Paket wird direkt über eine verschlüsselte Web-Adresse geholt, nicht über die Programmierschnittstelle von GitHub. | Ohne Anmeldung lässt GitHub nur 60 Abfragen pro Stunde und Netzwerkadresse zu, und Bauserver teilen sich diese Adressen. War das Kontingent erschöpft, wich das Werkzeug stillschweigend auf einen Zugangsweg aus, für den es keinen Schlüssel hatte — die Fehlermeldung deutete dann auf ein Schlüsselproblem, obwohl es keines war. Viermal passiert. Die naheliegende Alternative, den fehlenden Schlüsselnachweis nachzutragen, wurde ausprobiert und half nachweislich nicht: Der Abruf scheiterte eine Zeile später trotzdem. Preis: einmalig rund 1,4 MB mehr Übertragung je Einrichtung. | 17.12.2026 |
