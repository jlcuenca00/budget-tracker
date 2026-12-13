# Display currency catalog

The app bundles an offline snapshot of 153 active tender currencies from Unicode CLDR, filtered for 2026-12-13. The selectable currency is one app-wide display preference: changing it relabels existing and future amounts without converting, rounding or rewriting any ledger amounts. All tracking retains the existing integer-hundredths storage and up-to-two-decimal entry precision. This is not native minor-unit accounting for currencies with zero, three or four decimals, an exchange-rate service, or separate per-wallet currency accounting.

Sources:

- https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-core/supplemental/currencyData.json
- https://github.com/unicode-org/cldr-json/blob/main/cldr-json/cldr-numbers-full/main/en/currencies.json
- ISO 4217 maintenance agency and current-code information: https://www.six-group.com/en/products-services/financial-information/market-reference-data/data-standards.html

Use CLDR region entries with `_tender` not false and a date interval including the snapshot date, deduplicate codes, and use English display names/symbols. Exclude historical and non-tender fund/metal/test codes and cryptocurrencies. English standard symbols (for example CA$ and A$) are preferred over ambiguous narrow symbols. Alphabetic symbols use a separating space in formatted amounts. Searching accepts names, codes and symbols. No runtime download, account or network permission is required.

The source snapshot is not a promise of automatic future currency-code updates; refresh these data when currencies change. Preserve PHP fallback for unknown old preferences. The wallet table's original PHP field remains legacy metadata; the application preference is the authoritative display denomination for all screens. Do not use that legacy field for a future export's display currency without accounting for this preference.

Unicode data and software licensing notice is included in UNICODE_LICENSE.txt. No new package dependency is required.
