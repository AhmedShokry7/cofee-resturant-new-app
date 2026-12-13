# Localization report

Status: in progress. Product review strings use existing localization keys; subscription duration expectation now uses localized model label. Audit all user-facing strings, Arabic/English quality, date/time/number/currency/plural rules and narrow layouts remains pending.


## iOS system permission text — updated

Added Arabic and English `InfoPlist.strings` values for location, camera, and photo-library prompts. Location wording includes the verified address/nearby-branch and weather-recommendation uses and states that manual search/pin remains available. The base `Info.plist` parses as XML. Actual OS prompt rendering on iOS devices remains unverified.