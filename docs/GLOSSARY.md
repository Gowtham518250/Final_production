# Retail Mind Glossary

| Canonical term | Meaning | Existing key/translation source | Telugu | Other supported languages | Screens |
|---|---|---|---|---|---|
| Bill | A document representing a sale to a customer | Existing invoice/localization keys | బిల్ | Preserve existing translations | Billing, Bills, Transactions |
| GST invoice | Formal tax invoice PDF or export | Existing GST/invoice keys | GST ఇన్వాయిస్ | Preserve existing translations | Invoice, GST export |
| Payment | Money received or paid | Existing payment keys | చెల్లింపు | Preserve existing translations | Payment sheet, Transactions |
| Transactions | Payment movements and accounting entries | Existing transaction keys | लेनदेन / लेन-देन | Preserve existing translations | Transactions, Reports |
| Udhaar | Credit given to a customer | Existing khata keys | ఉధార్ | Preserve existing translations | Khata |
| Money to collect | Plain-language explanation of Udhaar balances | New UI should reuse existing localized balance wording | తీసుకోవాల్సిన డబ్బు | Translate via existing localization system | Home, Khata |

The `/invoices` route remains under review. It must become a canonical Bills listing only after route and implementation verification. Existing invoice and financial records will not be changed.
