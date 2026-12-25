# SentryAssets Docs

Quellen der Dokumentation unter [docs.sentry-assets.de](https://docs.sentry-assets.de), auf Deutsch und Englisch. Gebaut mit Astro und Starlight als statische Seite.

## Lokal starten

```bash
npm ci
npm run dev       # Entwicklungsserver mit Neuladen
npm run check     # Build und Prüfung: interne Links, Anker, beide Sprachen, verbotene Begriffe
npm run preview   # gebaute Seite ansehen
```

Die Node-Version steht in `.nvmrc`.

## Aufbau

| Pfad | Inhalt |
|---|---|
| `src/content/docs/` | Seiten auf Deutsch (Standard) |
| `src/content/docs/en/` | dieselben Seiten auf Englisch, mit gleichem Pfad |
| `astro.config.mjs` | Seitenleiste, Sprachen, Integrationen |
| `src/styles/custom.css` | Farben und Formen nach dem Design-System von SentryAssets |
| `src/components/` | Wortmarke, Fußzeile und Liste der Neuigkeiten |
| `src/loaders/changelog.ts` | füllt die Seite „Changelog“ beim Bau aus `CHANGELOG.md` des Produkt-Repositorys |
| `src/starlightRouteData.ts`, `src/seo/` | Social Cards, Robots-Direktiven und strukturierte Daten |
| `public/_headers` | Sicherheits- und Cache-Header für Cloudflare Pages |
| `scripts/check-content.mjs` | Prüfung nach dem Build |
| `scripts/make-images.mjs` | erzeugt Social Cards und PNG-Icons in `public/` |

## Schreiben

- Jede Seite gibt es in beiden Sprachen; `npm run check` meldet fehlende.
- Frontmatter mit `title`, `description` und `sidebar.label`/`sidebar.order`; neue Seiten zusätzlich in die Seitenleiste in `astro.config.mjs`.
- Deutsch in der Sie-Form, Bezeichnungen der Oberfläche wörtlich wie in der App.
- Diagramme in Mermaid, Platzhalter wie `example.test`, nie echte Hosts, Schlüssel oder Tokens.
- Funktionen ab Pro beginnen mit `<Badge text="Pro" variant="note" />`.

## Neuigkeiten und Changelog

- Ein Artikel je neuer Funktion unter `src/content/docs/neuigkeiten/` und `src/content/docs/en/neuigkeiten/`, mit `news.date` und `news.edition` (`Community` oder `Pro`) im Frontmatter. Die Seite „Neuigkeiten“ listet ihn von selbst, die Startseite zeigt den neuesten. Neuigkeiten und Changelog stehen in der Kopfleiste (`src/components/SocialIcons.astro`), nicht in der Seitenleiste.
- Der Changelog entsteht bei jedem Bau neu. Solange das Produkt-Repository keine `CHANGELOG.md` hat, zeigt die Seite einen Hinweis; bei jedem anderen Fehler bricht der Bau ab. Die Startseite nennt die neueste veröffentlichte Version. Nach einem Release muss die Website neu gebaut werden.
- Zum Ausprobieren nimmt `CHANGELOG_URL` eine andere Adresse.
