# DuckDeck

[![Controlli](https://github.com/DuckF0rge/duckdeck/actions/workflows/controlli.yml/badge.svg?branch=main)](https://github.com/DuckF0rge/duckdeck/actions/workflows/controlli.yml)

Un coltellino svizzero tascabile per la sicurezza informatica: un'app Flutter su un vecchio telefono Android (Samsung Galaxy A10) che dialoga via Bluetooth con una ESP32-S3.

## Cosa fa oggi

- Scansiona la rete Wi-Fi locale (assume una /24)
- Trova i dispositivi tramite ping e connessioni TCP
- Mostra le porte note aperte e, se il router lo fornisce, il nome
- Ricorda i dispositivi conosciuti, con un'etichetta scelta da te (tocca un dispositivo)
- Mette in cima i dispositivi nuovi, cioè quelli che non hai ancora riconosciuto
- Segnala i servizi da controllare: FTP, Telnet, MQTT senza TLS, ADB via rete
- Elenca i dispositivi Bluetooth Low Energy vicini, dal segnale più forte al più debole
- Ti guida verso un dispositivo Bluetooth seguendo il segnale (toccalo nella lista)
- Evidenzia i possibili localizzatori vicini (AirTag, SmartTag, Tile e altri); indica la presenza, non se ti seguono
- Si collega via Bluetooth alla ESP32-S3 e ne comanda il LED, dopo un abbinamento con codice
- Fa scrivere alla scheda, come tastiera USB, i testi salvati nell'app
- Riconosce il tipo di una tessera a 13,56 MHz, dice se è facile da copiare e ne legge il contenuto (MIFARE Classic con chiavi note)

Non richiede il root.

Su Android 11 e precedenti la ricerca Bluetooth richiede il permesso di posizione e la posizione attiva: DuckDeck non legge né salva dove ti trovi.

## Roadmap

- [x] Guardiano di rete: dispositivi conosciuti e avviso sui nuovi (v0.1.0)
- [x] Bluetooth: scansione, ricerca guidata e avviso sui tracker (v0.2.0)
- [x] Collegamento protetto con la ESP32-S3 (v0.3.0)
- [ ] Telecomando infrarossi con ESP32
- [ ] Controllo tessere RFID
- [ ] Tastiera automatica con ESP32-S3
- [ ] MAC address e produttore (richiede il root)

## Avvio

Serve Flutter e un telefono con il debug USB attivo.

```
flutter pub get
flutter run
```

## Firmware ESP32

In `firmware/` c'è il progetto PlatformIO per la ESP32-S3. Per ora espone un servizio Bluetooth con cui accendere e spegnere il LED della scheda e farle scrivere testi sul PC.

**Lettore tessere.** Un RC522, alimentato a **3,3 V**: SDA/SS=10, MOSI=11, SCK=12, MISO=13, RST=14. DuckDeck guarda solo come la tessera si presenta: ne legge il contenuto solo delle MIFARE Classic aperte da chiavi note (di fabbrica o diffuse), e non esegue attacchi per indovinare le chiavi.

**Tastiera.** Collega al PC la porta USB (OTG) della scheda; la UART serve per caricare il firmware e per il monitor seriale. Il layout è quello USA: si cambia in `firmware/src/tastiera.cpp`. Premi BOOT per interrompere la scrittura. La scheda accetta solo testo, non scorciatoie.

**Sicurezza.** Comandi e stato sono accessibili solo a un telefono abbinato (LE Secure Connections con codice). Il codice è casuale, cambia a ogni tentativo e compare solo nel monitor seriale: serve quindi l'accesso fisico alla scheda. L'app, una volta abbinata, si collega solo a quella scheda. Per dimenticare tutti i telefoni, tieni premuto BOOT per 5 secondi.

```
pio run -d firmware -t upload
```

## Uso responsabile

Usa DuckDeck solo su reti e dispositivi tuoi, o per i quali hai il permesso esplicito.
