# German-only UI through gen-l10n, with a comma or a point as decimal input

The app shows its user interface (UI) in German only. All UI strings go through Flutter's `gen-l10n` from the start, in Application Resource Bundle (ARB) files with `de` as the only locale. A second language later means adding one ARB file.

The app shows weights with a decimal comma, for example "102,5". Weight input accepts a comma and a point as the decimal separator, so "102,5" and "102.5" both give a weight of 102.5 kg. The numeric keyboard on Android shows a comma or a point depending on the device, so accepting both works with every keyboard.

Code, `GLOSSARY.md`, issues, and docs stay in English.

## Consequences

- Every new UI text gets an entry in the `de` ARB file instead of a string in the code.
- Weight parsing accepts both decimal separators, and a test covers both.

## Considered options

- **German strings hardcoded in the code**: a second language later means finding and rewriting every string. The old app hardcoded its strings in `core/constants/localization.dart`, and its internationalization (i18n) issue `sdresselmann/Herculade#74` was never finished ([Ticket triage](https://github.com/sdresselmann/herculade/wiki/Ticket-triage), lesson 4).
- **German and English from the start**: every new text is written twice, and no user needs English.
- **English only**: the owner is the only user and reads German.
- **Comma only as decimal input**: a keyboard without a comma key could not enter decimals.
- **Decimal separator from the device locale**: the app behaves differently on each device.
