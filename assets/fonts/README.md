# Bundled Fonts

All fonts in this directory are free and licensed under the SIL Open Font
License 1.1 (see `OFL.txt` in each family folder). They were obtained from
Google Fonts (github.com/google/fonts, `ofl/` directory). Envato Elements
fonts are subscription-licensed and are intentionally not bundled.

Each family ships static Regular (400) and Bold (700) TTFs, declared in
`pubspec.yaml` and listed in `AppFont` (`lib/services/font_service.dart`).
The in-app font picker lives in Settings → Font (Change Font screen,
`lib/screens/font_screen.dart`). Non-Latin scripts (Devanagari, Arabic, CJK,
…) render through the platform fallback fonts via `fontFamilyFallback`,
ordered per locale in `lib/services/font_service.dart`.

| Style               | Families |
|---------------------|----------|
| Geometric sans      | Montserrat, Poppins, Barlow, Kanit, Prompt |
| Friendly / rounded  | Rubik, Nunito, Comfortaa, Overlock, Nobile |
| Humanist sans       | Lato, Fira Sans, Mukta, Hind, Sarabun, Yantramanav, Oxygen, Cantarell, Gudea, Alegreya Sans, Martel Sans, PT Sans, Sintony |
| Technical sans      | Titillium Web, Rajdhani, Play, Chakra Petch |
| Condensed           | Oswald, IBM Plex Sans Condensed |
| Serif               | PT Serif, IBM Plex Serif, Spectral, Martel, Neuton, Caladea |
| Slab serif          | Arvo, Zilla Slab |
| Monospace           | IBM Plex Mono, Courier Prime, Cousine, Fira Mono, Lekton |
| Handwriting         | Kalam, Mali, Amatic SC |
| Decorative display  | Oleo Script, Sansita |

Montserrat, Poppins, Rubik, Oswald, Nunito and Comfortaa are styled after
the commercial Fontfabric catalog (Nexa / Gabriel Sans, Mont, Muller, Uni
Sans).
