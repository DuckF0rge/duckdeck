# DuckDeck

[![Controlli](https://github.com/DuckF0rge/duckdeck/actions/workflows/controlli.yml/badge.svg?branch=main)](https://github.com/DuckF0rge/duckdeck/actions/workflows/controlli.yml)

Un coltellino svizzero tascabile per la sicurezza informatica: un'app Flutter su un vecchio telefono Android (Samsung Galaxy A10) che dialoga via Bluetooth con una ESP32-S3. Progetto personale di studio e testing.

Non richiede il root.

## Cosa fa

### Rete
- Scansiona la rete Wi-Fi locale (assume una /24), trovando i dispositivi con ping e connessioni TCP
- Mostra le porte note aperte e, se il router lo fornisce, il nome del dispositivo
- Ricorda i dispositivi conosciuti con un'etichetta scelta da te, e mette in cima quelli nuovi
- Segnala i servizi da controllare: FTP, Telnet, MQTT senza TLS, ADB via rete

### Bluetooth
- Elenca i dispositivi Bluetooth Low Energy vicini, dal segnale più forte al più debole
- Ti guida verso un dispositivo seguendo il segnale, per ritrovarlo
- Evidenzia i possibili localizzatori (AirTag, SmartTag, Tile e altri): indica la presenza, non se ti seguono

### ESP32-S3
- Si collega alla scheda dopo un abbinamento con codice (LE Secure Connections) e ne comanda il LED
- Fa scrivere alla scheda, come tastiera USB, i testi salvati nell'app

### Radio 433 MHz (modulo CC1101)
- Verifica la presenza del modulo (cattura e analisi dei telecomandi in arrivo)

### Tessere (lettore RC522)
- Riconosce il tipo di una tessera a 13,56 MHz e dice se è facile da copiare
- Legge e salva il contenuto delle MIFARE Classic apribili con chiavi note (di fabbrica o diffuse)

Su Android 11 e precedenti la ricerca Bluetooth richiede il permesso di posizione e la posizione attiva: DuckDeck non legge né salva dove ti trovi.

## Roadmap

- [x] Guardiano di rete: dispositivi conosciuti e avviso sui nuovi (v0.1.0)
- [x] Bluetooth: scansione, ricerca guidata e avviso sui tracker (v0.2.0)
- [x] Collegamento protetto con la ESP32-S3 (v0.3.0)
- [x] Tastiera automatica con ESP32-S3 (v0.4.0)
- [x] Controllo e lettura delle tessere RFID (v0.4.0)
- [ ] Clonazione di tessere deboli su magic card
- [ ] Telecomando infrarossi con ESP32
- [~] Radio 433 MHz: rilevamento del modulo; ascolto e registrazione in arrivo
- [ ] Rapporto di sicurezza che raccoglie tutti i risultati
- [ ] MAC address e produttore dei dispositivi di rete (richiede il root)

## Avvio dell'app

Serve Flutter e un telefono con il debug USB attivo.

```
flutter pub get
flutter run
```

## Firmware ESP32

In `firmware/` c'è il progetto PlatformIO per la ESP32-S3. Si carica dalla porta **UART**:

```
pio run -d firmware -t upload
```

**Collegamento.** Comandi e stato sono accessibili solo a un telefono abbinato. Il codice di abbinamento è casuale, cambia a ogni tentativo e compare solo sul monitor seriale, quindi serve l'accesso fisico alla scheda. L'app, una volta abbinata, si collega solo a quella scheda. Per dimenticare tutti i telefoni, tieni premuto BOOT per 5 secondi.

**Tastiera.** Collega al PC la porta USB (OTG) della scheda; la UART resta per firmware e monitor. Il layout è quello USA, si cambia in `firmware/src/tastiera.cpp`. Premi BOOT per interrompere la scrittura. La scheda accetta solo testo, non scorciatoie.

**Lettore tessere.** Un RC522 alimentato a **3,3 V**: SDA/SS=10, MOSI=11, SCK=12, MISO=13, RST=14. Legge il contenuto solo delle MIFARE Classic aperte da chiavi note e non esegue attacchi per indovinare le chiavi.

**Radio 433 MHz.** Un modulo CC1101 alimentato a **3,3 V**, sullo stesso bus SPI del lettore: SCK=12, MISO(SO)=13, MOSI(SI)=11, CSN=5, GDO0=4, GDO2=6. Per ora l'app ne verifica solo la presenza. Serve per studiare i telecomandi a 433 MHz dei propri dispositivi.

## Uso responsabile

DuckDeck è uno strumento di studio. Usalo solo su reti, dispositivi e tessere tuoi, o per i quali hai un permesso esplicito.
