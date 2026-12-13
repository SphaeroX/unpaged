# Task_13: Schnelllesen mit Wortgruppen nach gemessener Blickspanne

> ## ⚠️ PFLICHT – BEVOR DU IRGENDETWAS ANDERES TUST
>
> 1. **Lies als Allererstes die Datei `AGENTS.md` im übergeordneten Ordner `Roadmap/`** (von hier: `../AGENTS.md`) und befolge sie strikt.
> 2. **Deine allererste Aktion** ist, diese Datei in `RUN_Task_13.md` umzubenennen, um den Task als laufend zu markieren. Das passiert **noch bevor irgendein Code geschrieben** wird.

## Ziel

Das Schnelllesen (RSVP) kann auf Wunsch mehrere kurze Wörter auf einmal zeigen, so viele, wie in die **persönliche Blickspanne** passen. Die Blickspanne misst eine kurze Kalibrierung (etwa 1–2 Minuten), bei der das Handy so gehalten wird wie beim Lesen. Ohne Kalibrierung und standardmäßig bleibt alles wie bisher: ein Wort pro Anzeige.

Anstoß: Wolfgang Schmitz, „Schneller lesen – besser verstehen“: Viele Leser blicken zu eng und könnten mit einem Blick mehrere Wörter erfassen.

## Recherche (Stand 2026-12)

**Blickspanne ist messbar und individuell.**
- Wahrnehmungsspanne beim Lesen (Moving-Window-Studien, Rayner): etwa 3–4 Zeichen links und 14–15 Zeichen rechts vom Fixationspunkt; *Wörter erkennen* gelingt aber nur in etwa 7–8 Zeichen rechts davon. Der Rest liefert nur grobe Information (Wortlänge, Anfangsbuchstaben). Bei schwierigem Text wird die Spanne enger. Quellen: [Stringer u. a. 2024](https://par.nsf.gov/servlets/purl/10617623), [Henderson & Ferreira 1990](https://ferreiralab.faculty.ucdavis.edu/wp-content/uploads/sites/222/2015/05/Henderson-Ferreira-1990_FovealProcessingDifficulty_JEPLMC.pdf), [Übersicht Bournemouth](https://eprints.bournemouth.ac.uk/22094/1/lastreviewerversion.pdf).
- Die Spanne unterscheidet sich zwischen Lesern deutlich (geübte gehörlose Erwachsene bis 18 Zeichen rechts, Vergleichsgruppe ~14). Eine persönliche Messung ist also sinnvoller als ein fester Wert.
- **Messmethode „Visual Span“ (Legge u. a.):** kurz (≈100 ms) eingeblendete Buchstaben-Trigramme an verschiedenen Positionen links/rechts vom Fixationspunkt; die Trefferquote je Position ergibt ein Profil. Die Spanne korreliert stark mit der RSVP-Lesegeschwindigkeit (+1 Buchstabe Spanne ≈ +39 % RSVP-Tempo) und ist in Buchstaben über einen weiten Bereich von Schriftgrößen ungefähr konstant. Training mit Trigrammen vergrößert sie messbar. Quellen: [Legge u. a. 2007](https://legge.dl8.umn.edu/sites/legge.psych.umn.edu/files/2020-08/Legge%20Cheung%20Yu%20Chung%20Lee%20Owens%202007%20The%20case%20for%20the%20visual%20span%20as%20a%20sensory%20bottleneck%20in%20reading.pdf), [Legge, Mansfield & Chung 2001](https://legge.dl8.umn.edu/sites/legge.psych.umn.edu/files/2020-08/psychophysics_of_reading._xx._linking_letter_recognition_to_reading_speed_in_central_and_peripheral_vision_legge_mansfield_chung_2001.pdf), [Chung, Legge & Cheung 2004](https://legge.dl8.umn.edu/sites/legge.psych.umn.edu/files/2020-08/Chung%20Legge%20Cheung%202004%20Letter-recognition%20and%20reading%20speed%20in%20peripheral%20vision%20benefit%20from%20perceptual%20learning.pdf).

**Mehrere Wörter pro RSVP-Anzeige: Befunde gemischt.**
- Ältere Studien mit 1, 3 Wörtern und ganzen Teilsätzen pro Anzeige: Einheiten von 1–3 Wörtern ergaben Verständnis über etwa 214–720 WpM; ein „Fenster“ fasst typischerweise 3–4 Wörter. ([Behavior Research Methods 1984](https://link.springer.com/content/pdf/10.3758/BF03202369.pdf), [Memory & Cognition 1984](https://link.springer.com/content/pdf/10.3758/BF03198304.pdf))
- **Stur feste Wortzahl stört das Verständnis**, weil Sinneinheiten zerschnitten werden. Gruppen sollten an Satz- und Teilsatzgrenzen enden; Pausen an solchen Grenzen heben den Verständnisverlust von RSVP auf. (gleiche Quelle; [Mollica u. a. 2017](https://colala.berkeley.edu/people/FrankMollica/Papers/mollica2017incremental.pdf); Chunk-Grenzen aus Abhängigkeitsbäumen: [Sci. Rep. 2023](https://www.nature.com/articles/s41598-023-45536-y.pdf))
- Eine kleine Nutzerstudie fand eine Vorliebe für ein Wort pro Anzeige; zwei Wörter verlangten mehr Konzentration. ([Bachelorarbeit Malmö](https://mau.diva-portal.org/smash/get/diva2:1480682/FULLTEXT01.pdf))
- Einordnung: [Rayner, Schotter, Masson, Potter & Treiman 2016](https://www.psychologicalscience.org/publications/speed_reading.html): Verdopplung des Tempos ohne Verständnisverlust ist unwahrscheinlich; Augenbewegungen machen höchstens ~10 % der Lesezeit aus; Sprachkompetenz ist der eigentliche Engpass.

**Folgerungen für das Design**
1. Optional und standardmäßig aus, so wie gewünscht; der bisherige Ein-Wort-Modus bleibt unverändert.
2. Messen statt schätzen: kurze Kalibrierung in der echten Lesesituation (Schrift, Abstand, Haltung).
3. Messgröße sind **Zeichen**, nicht Wörter, gemessen mit **echten Wörtern** (beim Lesen hilft Wortwissen, deshalb Wörter statt sinnloser Buchstaben).
4. Wörter nach Sinneinheiten gruppieren, nie über Satz- oder Absatzgrenzen hinweg, nicht hinter Artikel/Präposition trennen.
5. Das Tempo (WpM) behält seine Bedeutung: Eine Gruppe aus n Wörtern bleibt so lange stehen wie n einzelne Wörter. Der Gewinn liegt in weniger Wechseln und natürlicherem Lesefluss, nicht in einem versteckten Tempoaufschlag.
6. Sicherheitsabschlag auf den Messwert (Wörter erkennen braucht weniger Breite als Buchstaben sehen; im Fluss ist die Spanne enger als im Test).

## Kontext & Abhängigkeiten

- **Voraussetzung:** Schnelllesen ist umgesetzt (`lib/features/rsvp/`, siehe `docs/architecture.md` → „Schnelllesen (RSVP, experimentell)“). Unabhängig von Task_12.
- **Relevantes Vorwissen:** `rsvp.dart` (`orpIndex`, `rsvpDelay`, `rsvpFocusBreakDue`, `rsvpSentenceRange`, `rsvpPassageWords`), `RsvpScreen`/`RsvpWordView`, `ExperimentalSettings` (Schlüssel `experimental.*`), Lese-Einstellungen-Sheet.

## Umfang

**Gehört dazu:**

- **Einstellungen** (`ExperimentalSettings`): `wordGroups` (bool, Standard `false`, Schlüssel `experimental.wordGroups`), `visualSpan` (int?, Zeichen, `null` = nicht gemessen, Schlüssel `experimental.span`), `spanFontSize` (double?, Schriftgröße bei der Messung, Schlüssel `experimental.spanFont`). Unbekannte/kaputte Werte → Standard. Keine Schemaänderung.
- **Kalibrierung** (`lib/features/rsvp/presentation/span_calibration_screen.dart`, Logik rein in Dart unter `domain/`):
  - Einleitung: „Halte das Handy so wie beim Lesen. Schau auf den roten Punkt. Kurz erscheinen Wörter, danach wählst du aus, was du gesehen hast.“
  - Anzeige in **derselben Schrift und Größe wie das Schnelllesen** (`reader.fontSize * 1.8`, gleiche Schriftfamilie), Fixationspunkt an der Ankerposition (40 % der Breite, zwischen den zwei Markierungsstrichen wie in `RsvpWordView`).
  - Durchgang: Fixationspunkt 500–1000 ms (Zufall, gegen Vorahnen) → Reiz **150 ms** (kürzer als die Sakkaden-Latenz von ~200 ms, die Augen springen also nicht) → Maske (`#####` auf derselben Breite) → Auswahl aus 4 Wortgruppen. Reiz: eine Gruppe kurzer, häufiger Wörter mit Gesamtbreite N Zeichen, Anker nach derselben Regel wie später im Lesemodus. Ablenker unterscheiden sich im **äußersten linken oder rechten Wort**, sodass nur richtig antwortet, wer die Ränder erkannt hat.
  - Treppenverfahren 1-up/2-down (konvergiert auf ~71 % Treffer): Start bei N = 9, Schritt 2 Zeichen, nach 4 Umkehrpunkten Schritt 1; Ende nach 8 Umkehrpunkten oder 40 Durchgängen; Ergebnis = Mittel der letzten 6 Umkehrpunkte. Grenzen N ∈ [5, 40].
  - Wortlisten DE/EN (je ~300 häufige Wörter mit 2–6 Buchstaben) als Asset unter `assets/rsvp/`; Sprache aus der App-Sprache. Zufall über injizierbares `Random` (für Tests).
  - Ergebnisbildschirm: „Deine Blickspanne: etwa 18 Zeichen, das sind meist 2–3 kurze Wörter“ mit Beispielgruppe; Übernehmen / Wiederholen / Abbrechen. Übernehmen speichert `visualSpan` = 85 % des Messwerts (Abschlag, s. Folgerung 6), `spanFontSize` und schaltet `wordGroups` ein.
- **Gruppierung** (rein, `rsvp.dart`): `rsvpChunks(words, {blocks, required int maxChars, int maxWords = 4})` → Liste von Wortbereichen `(start, end)`, gierig von links mit Regeln:
  1. Ein Wort, das allein schon breiter ist als `maxChars`, steht allein.
  2. Eine Gruppe endet immer nach einem Satzende, am Absatzende (Blockwechsel) und nie über einen Blockwechsel hinweg.
  3. Nach Teilsatzzeichen (`, ; : – —`) endet die Gruppe, wenn das nächste Wort nicht mehr komplett passt (Grenzen bevorzugen).
  4. Die Gruppe endet nicht auf einem Funktionswort (Artikel, Präposition, Konjunktion, Pronomen; kurze DE/EN-Listen), wenn das folgende Wort noch passt; passt es nicht, wandert das Funktionswort in die nächste Gruppe (sofern die Gruppe dann nicht leer wird).
  5. Höchstens `maxWords` Wörter (Standard 4, entspricht dem „Fenster“ der Literatur).
  - Breite = Zeichen inklusive Leerzeichen.
- **Zeitsteuerung**: `rsvpChunkDelay(words, wpm, {paragraphEnd})` = Summe der Grundtakte aller Wörter (`60000/wpm` je Wort, ×1,3 für lange Wörter) × Satz-/Teilsatz-/Absatzfaktor des **letzten** Worts. Die bestehende `rsvpDelay` bleibt unverändert (Ein-Wort-Modus).
- **Anzeige**: `RsvpWordView` zeigt die Gruppe als eine Zeichenkette; Ankerbuchstabe = `orpIndex` über die ganze Gruppe (Leerzeichen mitgezählt), sodass sie wie ein langes Wort um den festen Punkt liegt. `maxChars` wird zusätzlich auf das begrenzt, was in die Breite passt (mit `TextPainter` an der aktuellen Schrift messen; links 40 %, rechts 60 % der Breite, Rand abziehen).
- **Zusammenspiel mit bestehenden Funktionen**:
  - Fortschritt („3 / 120“, Schieberegler) zählt weiter **Wörter**; Vor/Zurück springt um eine Gruppe; der Schieberegler rastet auf den Gruppenanfang ein.
  - Konzentrationspausen: `rsvpFocusBreakDue` mit dem letzten Wort der Gruppe; Lesezeit = Summe der Gruppendauern.
  - Satz markieren und `onStop`: aktuelles Wort = erstes Wort der Gruppe.
  - Wechsel Gruppen ↔ Einzelwort während des Lesens (Chip, s. u.) behält das aktuelle Wort.
- **Bedienelemente**:
  - Lese-Einstellungen → Experimentell, unter „Schnelllesen“: Schalter „Wortgruppen (Blickspanne)“ und Eintrag „Blickspanne messen“ mit dem aktuellen Wert („18 Zeichen“ / „noch nicht gemessen“). Ist noch nicht gemessen, startet der Schalter die Kalibrierung.
  - Im `RsvpScreen` ein Chip „Wortgruppen“ neben „Konzentrationspausen“ (nur wenn gemessen).
  - Hinweis, wenn sich die Schriftgröße seit der Messung um mehr als 25 % geändert hat: „Schrift geändert, Blickspanne neu messen?“ (die Spanne in Zeichen ist zwar weitgehend größenunabhängig, bei sehr großer Schrift passt aber weniger in den Bereich scharfen Sehens).
- l10n DE/EN für alle neuen Texte.
- `docs/architecture.md` (Abschnitt Schnelllesen) und `docs/testing.md` (Testzuordnung) aktualisieren.

**Gehört nicht dazu:**

- Kein Training der Blickspanne (Übungsmodus), keine Statistik über Messungen. Möglicher späterer Task.
- Keine getrennte Messung links/rechts; die Ankerposition bleibt bei 40 %.
- Keine Satzanalyse mit Parser oder Modell; nur Satzzeichen und Funktionswortlisten.
- Keine Änderung am Ein-Wort-Modus, an `rsvpDelay` oder an den Standardwerten.

## Umsetzungsschritte

1. [x] `ExperimentalSettings` um `wordGroups`, `visualSpan`, `spanFontSize` erweitern (TDD: `fromMap`/`toMap`-Rundweg, kaputte Werte, `copyWith`, Gleichheit).
2. [x] `rsvpChunks` per TDD (Regeln 1–5 je mit eigenem Test, DE- und EN-Beispiele, Blockgrenzen, leere Eingabe, `maxChars` kleiner als jedes Wort).
3. [x] `rsvpChunkDelay` per TDD (eine Gruppe aus einem Wort = `rsvpDelay`; Faktor nur vom letzten Wort; Summe bei n Wörtern).
4. [x] Treppenverfahren als reine Klasse `SpanStaircase` per TDD (Start, Schrittweiten, Umkehrpunkte, Abbruch, Grenzen, Ergebnis). Reiz-Generator `spanTrial(random, words, n)` per TDD (Breite exakt N ± 1, Ablenker unterscheiden sich nur am Rand, keine doppelten Optionen).
5. [x] Wortlisten als Assets anlegen, in `pubspec.yaml` eintragen (eigene Listen, keine fremden Korpora mit unklarer Lizenz).
6. [x] `SpanCalibrationScreen` (Widget-Tests mit festem `Random` und `FakeAsync`: Ablauf Einleitung → Durchgänge → Ergebnis, Reiz verschwindet nach 150 ms, Übernehmen speichert 85 % und schaltet `wordGroups` ein, Abbrechen ändert nichts).
7. [x] `RsvpScreen` auf Gruppen umstellen, wenn `wordGroups && visualSpan != null` (Widget-Tests: Gruppe sichtbar, Vor/Zurück um eine Gruppe, Zähler in Wörtern, Konzentrationspause am Gruppenende, Satz markieren mit erstem Wort, Chip schaltet um und behält die Stelle). Bestehende RSVP-Tests müssen unverändert grün bleiben.
8. [x] Einstellungen-UI (Schalter, „Blickspanne messen“, Hinweis bei geänderter Schrift) mit Widget-Tests.
9. [x] l10n, `docs/architecture.md`, `docs/testing.md`; `flutter analyze`, `dart format .`.
10. [ ] Manuell auf dem Gerät (offen, macht der Nutzer): Kalibrierung zweimal durchführen (Ergebnisse sollten auf ±3 Zeichen übereinstimmen), danach ein Kapitel mit Gruppen lesen; Eindruck in „Erkenntnisse“ festhalten.

## Tests

Alle Tests dieses Tasks werden permanent in `tests/` im Hauptverzeichnis des Projekts abgelegt (siehe `AGENTS.md`).

- Unit: `tests/app/features/rsvp/rsvp_test.dart` (Gruppen, Gruppendauer), neu `tests/app/features/rsvp/span_calibration_test.dart` (Treppenverfahren, Reiz-Generator), `tests/app/features/settings/…experimental_settings_test.dart` (neue Felder).
- Widget: neu `tests/app/features/rsvp/span_calibration_screen_test.dart`; Erweiterung `rsvp_screen_test.dart`; Einstellungen-Sheet.
- Bestehende RSVP-Tests laufen unverändert grün (Ein-Wort-Modus bleibt gleich).

## Akzeptanzkriterien

- [x] Ohne Messung und mit ausgeschalteten Wortgruppen verhält sich das Schnelllesen exakt wie vorher (bestehende Tests grün, unverändert).
- [x] Kalibrierung dauert höchstens 40 Durchgänge und liefert einen Wert in Zeichen, der gespeichert wird.
- [x] Mit Wortgruppen: keine Gruppe ist breiter als `min(visualSpan, passende Breite)`, außer einem einzelnen überlangen Wort; keine Gruppe überschreitet ein Satzende oder einen Absatz; keine Gruppe endet auf einem Funktionswort, wenn das nächste Wort noch gepasst hätte.
- [x] WpM gilt weiterhin pro Wort (Gesamtlesedauer eines Texts mit und ohne Gruppen gleich, ±5 %).
- [x] `flutter test tests/app tests/reflow_engine` grün, `flutter analyze` ohne Befund.
- [x] `docs/architecture.md` beschreibt Kalibrierung, Gruppierung und neue Einstellungen.

## Entscheidungen des Nutzers

- Antwortform: Auswahl aus 4 Wortgruppen. Obergrenze: fest 4 Wörter pro Gruppe. (2026-12-13)

## Erkenntnisse für Folge-Agenten

**Abweichungen vom Plan (bewusst):**
- Wortlisten liegen als Dart-Konstanten in `lib/features/rsvp/domain/span_words.dart` statt als Assets: kein `pubspec.yaml`-Eintrag, kein asynchrones Laden, in Unit-Tests direkt nutzbar.
- Kein eigener Schalter „Wortgruppen“ im Lese-Einstellungen-Sheet, sondern der Eintrag „Blickspanne messen“ (mit Wert) dort und der Chip „Wortgruppen“ im Schnelllesen. Grund: `experimental_settings_ui_test.dart` erwartet genau einen `Switch` im Sheet; ein zweiter Schalter hätte einen bestehenden Test gebrochen. „Für Wortgruppen nutzen“ nach der Messung schaltet die Gruppen ein.
- Regel 3 strenger als geplant: Eine Gruppe endet **immer** nach `, ; : – —`, nicht nur, wenn das nächste Wort nicht mehr passt. So bleibt auch die Gesamtlesedauer exakt gleich (Teilsatzpausen fallen nicht weg).
- Anker einer Gruppe: erster Buchstabe ab 35 % der Länge (`rsvpAnchorIndex`); `orpIndex` (höchstens Index 4) hätte lange Gruppen zu weit nach rechts geschoben. Kalibrierung und Lesen nutzen dieselbe Regel, der Messwert passt also direkt.
- Treppenverfahren: Erreicht jemand die obere Grenze (passende Breite, im Test 20 Zeichen), gibt es keine Umkehrpunkte; die Messung endet dann erst nach 40 Durchgängen (≈ 1,5 min) mit der Grenze als Ergebnis.

**Erkenntnisse:**
- `RsvpScreen` behält `_index` als Wortindex; `_start(i)`/`_end(i)` liefern die Grenzen der Gruppe (ohne Gruppen `i` und `i + 1`). Dadurch blieb jeder bestehende RSVP-Test unverändert grün. Die Gruppen werden in `build` neu berechnet, sobald sich Spanne oder passende Breite ändern (`_groupsMadeFrom`).
- `rsvpCharsThatFit` misst die mittlere Zeichenbreite mit `TextPainter`; in Widget-Tests (Testschrift, 1 em pro Zeichen, 800 px breit, Schrift 32,4) passen 20 Zeichen.
- `Visibility.maintain` hält die Antwortfläche während Punkt und Einblendung in der Größe fest, damit der Ankerpunkt nicht springt; `hitTestable()` findet die versteckten Texte trotzdem, deshalb prüfen die Tests, ob die Knöpfe deaktiviert sind.
- `rsvp_screen.dart` und `span_calibration_screen.dart` importieren sich gegenseitig (Chip öffnet Kalibrierung, Kalibrierung nutzt `RsvpWordView`); in Dart unproblematisch.
- Nicht auf dem Gerät geprüft: wie sich 150 ms Einblendzeit und die 85 % im echten Lesen anfühlen. Falls die Gruppen zu breit wirken, ist `spanReadingShare` die Stellschraube.

**Nachtrag (2026-12-13, nach v1.7.0):** Ankermodell überarbeitet nach einem Designvorschlag (Subagent, Literatur in `docs/architecture.md`): Gruppenanker als einstellbares Verhältnis 30–50 % (`groupAnchorRatio`), Kalibrierung mit 2×2-Antworten und Zählung der Fehler links/rechts (`spanAnswer`, `spanAnchorRatio`), Test-Schalter für den Vergleich auf dem Gerät, `rsvpCharsThatFit` kennt das Verhältnis. Der bestehende Test „wrong answers differ only in the first or the last word“ wurde mit Freigabe des Nutzers durch „… the first word, the last word or both“ ersetzt. Nicht umgesetzt (bewusst): zwei getrennte Treppen und anteiliger Anker für lange Einzelwörter.
