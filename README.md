# Shush!

macOS 15 või uuema versiooni menüüribarakendus, mis lülitab mikrofonide vaigistust klahviga F5. Märgis püsib menüüribal ja väikese poolläbipaistva tähisena ekraani paremas ülanurgas kogu vaigistuse aja. Mitme kuvari korral on tähis igal kuvaril. Rakendus kontrollib ühendatud sisendseadmeid iga sekundi järel ja rakendab vaigistuse ka hiljem ühendatud mikrofonile.

## Ehitamine ja käivitamine

Vaja on Maci, macOS 15 või uuemat versiooni ja Apple’i Swift 6 käsureatööriistu. Xcode’i graafilist rakendust pole vaja.

```sh
./scripts/build-app.sh
open "dist/Shush!.app"
```

Valmis rakendus asub kaustas `dist/Shush!.app`. Püsivaks kasutamiseks tõsta see kausta `Applications`. Soovi korral lisa rakendus jaotises **System Settings → General → Login Items & Extensions → Open at Login** automaatselt käivituvate rakenduste hulka.

F5 kasutamiseks anna rakendusele luba jaotises **System Settings → Privacy & Security → Accessibility**. Menüü käsk **Open Accessibility settings** avab selle jaotise. Ilma loata saab mikrofoni vaigistada menüüst, kuid F5 ei tööta. Rakendus proovib otseteed pärast loa andmist uuesti sisse lülitada.

Apple’i klaviatuuril käivitab F5 vaikimisi dikteerimise. Ainult F5 kasutamiseks ava **System Settings → Keyboard → Keyboard Shortcuts → Function Keys** ja lülita sisse **Use F1, F2, etc. keys as standard function keys**. See muudab kogu ülemise klahvirea käitumist; klahvidele märgitud Maci funktsioonide kasutamiseks tuleb siis hoida all Fn-klahvi. Kui jätad selle seade välja lülitatuks, proovi **Fn + F5**. Vajaduse korral muuda dikteerimise otseteed Keyboard → Dictation jaotises.

## Olekud

- Mikrofoni märk tähendab, et rakenduse vaigistus on välja lülitatud.
- Läbikriipsutatud mikrofoni märk tähendab, et kõigi tuvastatud sisendseadmete vaigistus õnnestus.
- Hoiatusmärk tähendab, et mõnda seadet ei saanud vaigistada või taastada. Ava menüüst veateade ja seadmete loend.

Ekraanil olev tähis näitab vaigistuse õnnestumisel läbikriipsutatud mikrofoni ja teksti **MIC MUTED**. Kui mõnd seadet ei saa vaigistada, näitab see hoiatusmärki ja teksti **MUTE UNAVAILABLE**. Tähis kaob vaigistuse väljalülitamisel ega takista selle all olevate akende klõpsamist. Ta on nähtav ka teistel töölaudadel ja täisekraani rakenduste kohal.

Rakendus püüab vaigistada kõik ühendatud sisendseadmed, sest kõnerakendus võib kasutada süsteemi vaikemikrofonist erinevat seadet. Ta kasutab esmalt seadme sisendi vaigistust; selle puudumisel seab toetatud sisendi helitugevuse nulli. Vaigistuse lõpetamisel taastab ta varasema seadistuse.

Kõik välised ja virtuaalsed mikrofonid ei paku macOS-ile kirjutatavat vaigistus- ega helitugevusjuhtimist. Sellise seadme korral näitab rakendus hoiatust. See ei saa takistada teisel rakendusel või seadme enda juhtnupul vahepeal vaigistust muutmast; rakendus kontrollib seadeid uuesti ligikaudu iga sekundi järel. Rakendus ei ole turvapiirang ega taga, et heli ei saa selle lühikese aja jooksul edasi minna.

Loe kohaliku Maci sisendseadmete nimed ja juhtimisvõimalused muutusi tegemata:

```sh
"dist/Shush!.app/Contents/MacOS/MacMicMute" --list-inputs
```

## Testid

```sh
swift test
```

Testid kasutavad seadmete jäljendit ega vaja mikrofoni, tootmiskeskkonna teenuseid ega kasutajakontot. Rakendus ei kasuta paroole ega keskkonnamuutujaid; `.env.example` näitab kohaliku arenduse vaikeseadet.
