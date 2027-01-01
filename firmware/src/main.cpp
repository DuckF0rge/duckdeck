#include <Arduino.h>
#include <BLEDevice.h>
#include <BLESecurity.h>
#include <BLEServer.h>

#include <atomic>

#include "protocollo.h"
#include "tastiera.h"
#include "radio.h"
#include "tessere.h"

#ifndef CONFIG_NIMBLE_ENABLED
#error "Questo firmware usa le funzioni di sicurezza di NimBLE"
#endif

// Il Bluetooth lavora in un task separato: qui annota solo cosa e' successo,
// e il loop se ne occupa.
std::atomic<bool> ledRichiesto{false};
std::atomic<bool> telefonoCollegato{false};

struct Testo {
  size_t lunghezza;
  char caratteri[protocollo::kTestoMax];
};
QueueHandle_t testi = nullptr;
std::atomic<bool> testoRifiutato{false};
std::atomic<bool> letturaRichiesta{false};
std::atomic<bool> dumpRichiesto{false};
std::atomic<bool> radioRichiesta{false};

// Per quanto aspettare che venga avvicinata una tessera.
constexpr uint32_t kAttesaTesseraMs = 10000;

BLECharacteristic* stato = nullptr;
bool ledAttuale = false;

// Tenendo premuto BOOT per questo tempo la scheda dimentica i telefoni.
constexpr uint8_t kPulsante = 0;
constexpr uint32_t kPressioneMs = 5000;

class Connessioni : public BLEServerCallbacks {
  void onConnect(BLEServer*) override {
    telefonoCollegato = true;
    Serial.println("Telefono collegato");
  }

  void onDisconnect(BLEServer*) override {
    telefonoCollegato = false;
    Serial.println("Telefono scollegato");
  }
};

class Sicurezza : public BLESecurityCallbacks {
  void onPassKeyNotify(uint32_t codice) override {
    Serial.printf("Codice di abbinamento: %06lu\n", (unsigned long)codice);
  }

  // Un telefono puo' anche cifrare senza codice: cosi' pero' non sappiamo chi
  // e', quindi lo dimentichiamo e chiudiamo il collegamento.
  void onAuthenticationComplete(ble_gap_conn_desc* c) override {
    if (c->sec_state.encrypted && c->sec_state.authenticated) {
      Serial.println("Telefono riconosciuto");
      return;
    }
    Serial.println("Telefono non riconosciuto, lo scollego");
    if (c->sec_state.encrypted) ble_store_util_delete_peer(&c->peer_id_addr);
    ble_gap_terminate(c->conn_handle, BLE_ERR_REM_USER_CONN_TERM);
  }
};

class Comandi : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    const uint8_t* dati = c->getData();
    const size_t lunghezza = c->getLength();
    bool acceso = false;
    if (protocollo::leggiLed(dati, lunghezza, acceso)) {
      ledRichiesto = acceso;
    } else if (protocollo::eTesto(dati, lunghezza)) {
      accoda(dati + 1, lunghezza - 1);
    } else if (protocollo::eLettura(dati, lunghezza)) {
      letturaRichiesta = true;
    } else if (protocollo::eDump(dati, lunghezza)) {
      dumpRichiesto = true;
    } else if (protocollo::eRadioCerca(dati, lunghezza)) {
      radioRichiesta = true;
    } else {
      Serial.println("Comando non valido, ignorato");
    }
  }

  // Un testo alla volta: se la scheda sta gia' scrivendo, rifiuta.
  void accoda(const uint8_t* dati, size_t lunghezza) {
    static Testo testo;
    if (!protocollo::testoValido(dati, lunghezza)) {
      testoRifiutato = true;
      return;
    }
    testo.lunghezza = lunghezza;
    memcpy(testo.caratteri, dati, lunghezza);
    if (xQueueSend(testi, &testo, 0) != pdTRUE) testoRifiutato = true;
  }
};

void impostaLed(bool acceso) {
  ledAttuale = acceso;
  const uint8_t luce = acceso ? 40 : 0;
  rgbLedWrite(RGB_BUILTIN, luce, luce, 0);

  const uint8_t messaggio[] = {protocollo::kLed, uint8_t(acceso ? 1 : 0)};
  stato->setValue(messaggio, sizeof(messaggio));
  stato->notify();
  Serial.println(acceso ? "LED acceso" : "LED spento");
}

void rispondi(const uint8_t* messaggio, size_t lunghezza) {
  stato->setValue(messaggio, lunghezza);
  stato->notify();
  // Chi si collega dopo legge lo stato del LED, non l'ultima risposta.
  const uint8_t led[] = {protocollo::kLed, uint8_t(ledAttuale ? 1 : 0)};
  stato->setValue(led, sizeof(led));
}

void comunica(protocollo::Esito esito) {
  const uint8_t messaggio[] = {protocollo::kTesto, uint8_t(esito)};
  rispondi(messaggio, sizeof(messaggio));
}

void comunica(protocollo::Lettura esito, const tessere::Tessera& t = {}) {
  uint8_t messaggio[5 + sizeof(t.uid)] = {protocollo::kTessera, uint8_t(esito)};
  size_t lunghezza = 2;
  if (esito == protocollo::Lettura::trovata) {
    messaggio[2] = t.atqa[1];
    messaggio[3] = t.atqa[0];
    messaggio[4] = t.sak;
    memcpy(messaggio + 5, t.uid, t.lunghezzaUid);
    lunghezza = 5 + t.lunghezzaUid;
  }
  rispondi(messaggio, lunghezza);
}

// Per interrompere la scrittura: premere BOOT, o scollegare il telefono.
bool daFermare() {
  return digitalRead(kPulsante) == LOW || !telefonoCollegato;
}

void controllaTesti() {
  static Testo testo;
  if (testoRifiutato.exchange(false)) {
    Serial.println("Testo rifiutato");
    comunica(protocollo::Esito::rifiutato);
  }
  if (xQueuePeek(testi, &testo, 0) != pdTRUE) return;
  const protocollo::Esito esito =
      tastiera::scrivi(testo.caratteri, testo.lunghezza, daFermare);
  // Tolto solo ora, cosi' durante la scrittura la coda risulta occupata.
  xQueueReceive(testi, &testo, 0);
  // Nel registro va l'esito, mai il testo.
  Serial.printf("Testo di %u caratteri, esito %u\n", unsigned(testo.lunghezza),
                unsigned(esito));
  comunica(esito);
}

void controllaTessere() {
  static bool inCorso = false;
  static uint32_t inizio = 0;
  if (letturaRichiesta.exchange(false) && !inCorso) {
    if (!tessere::accendi()) {
      Serial.println("Lettore RC522 non trovato");
      comunica(protocollo::Lettura::senzaLettore);
      return;
    }
    inCorso = true;
    inizio = millis();
  }
  if (!inCorso) return;

  tessere::Tessera t = {};
  if (tessere::cerca(t)) {
    // Nel registro va il tipo, mai il numero della tessera.
    Serial.printf("Tessera letta, SAK %02x\n", t.sak);
    comunica(protocollo::Lettura::trovata, t);
  } else if (!telefonoCollegato || millis() - inizio > kAttesaTesseraMs) {
    comunica(protocollo::Lettura::nessuna);
  } else {
    return;
  }
  inCorso = false;
  tessere::spegni();
}

void controllaRadio() {
  if (!radioRichiesta.exchange(false)) return;
  const bool trovato = radio::presente();
  const uint8_t m[] = {protocollo::kRadio, uint8_t(trovato ? 1 : 0)};
  rispondi(m, sizeof(m));
  Serial.println(trovato ? "CC1101 trovato" : "CC1101 non trovato");
}

void controllaDump() {
  if (!dumpRichiesto.exchange(false)) return;

  // 0x03 = errore: [kDump, 0x03, motivo] (0 nessuna tessera, 1 non Classic, 2 lettore)
  if (!tessere::accendi()) {
    const uint8_t m[] = {protocollo::kDump, 0x03, 2};
    rispondi(m, sizeof(m));
    return;
  }
  tessere::Tessera t = {};
  if (!tessere::cerca(t)) {
    const uint8_t m[] = {protocollo::kDump, 0x03, 0};
    rispondi(m, sizeof(m));
    tessere::spegni();
    return;
  }
  const uint8_t settori = tessere::numeroSettori(t.sak);
  if (settori == 0) {
    const uint8_t m[] = {protocollo::kDump, 0x03, 1};
    rispondi(m, sizeof(m));
    tessere::spegni();
    return;
  }

  uint8_t letti = 0;
  for (uint8_t s = 0; s < settori && telefonoCollegato; s++) {
    tessere::SettoreLetto r = {};
    const uint8_t esito = tessere::leggiSettore(t, s, r);
    // 0x00 = intestazione settore: [kDump, 0x00, settore, esito, keyType, keyIndex]
    const uint8_t intestazione[] = {
        protocollo::kDump, 0x00, s, esito,
        uint8_t(esito == 0 ? r.keyType : 0xff),
        uint8_t(esito == 0 ? r.keyIndex : 0xff)};
    rispondi(intestazione, sizeof(intestazione));
    delay(15);
    if (esito != 0) continue;
    letti++;
    // 0x01 = blocco: [kDump, 0x01, settore, blocco, 16 byte] = 20 byte, entra
    // in una notifica anche con l'MTU minimo.
    for (uint8_t b = 0; b < tessere::kBlocchiPerSettore; b++) {
      uint8_t m[20] = {protocollo::kDump, 0x01, s, b};
      memcpy(m + 4, r.blocchi[b], 16);
      rispondi(m, sizeof(m));
      delay(15);
    }
  }
  // 0x02 = fine: [kDump, 0x02, settori totali, settori letti]
  const uint8_t messaggioFine[] = {protocollo::kDump, 0x02, settori, letti};
  rispondi(messaggioFine, sizeof(messaggioFine));
  tessere::fine();
  // Nel registro vanno i conteggi, mai il contenuto della tessera.
  Serial.printf("Dump: %u/%u settori letti\n", unsigned(letti), unsigned(settori));
}

void proteggi() {
  BLESecurity::setCapability(ESP_IO_CAP_OUT);  // sa solo mostrare il codice
  BLESecurity::setInitEncryptionKey();
  BLESecurity::setRespEncryptionKey();
  // Ricorda i telefoni, pretende il codice, usa le Secure Connections.
  BLESecurity::setAuthenticationMode(true, true, true);
  // Rifiuta il vecchio abbinamento, il cui codice si ricava intercettandolo.
  ble_hs_cfg.sm_sc_only = 1;
  // Codice casuale, diverso a ogni tentativo: mai scritto nel sorgente.
  BLESecurity::setPassKey(false);
  BLESecurity::regenPassKeyOnConnect(true);
  // L'abbinamento lo avvia l'app, non la scheda a ogni collegamento.
  BLESecurity::setForceAuthentication(false);
  BLEDevice::setSecurityCallbacks(new Sicurezza());
}

void controllaPulsante() {
  static uint32_t inizio = 0;
  static bool fatto = false;
  if (digitalRead(kPulsante) == HIGH) {
    inizio = 0;
    fatto = false;
    return;
  }
  if (inizio == 0) inizio = millis();
  if (fatto || millis() - inizio < kPressioneMs) return;
  fatto = true;
  ble_store_clear();
  Serial.println("Telefoni dimenticati, riavvio");
  Serial.flush();
  ESP.restart();
}

void setup() {
  Serial.begin(115200);
  pinMode(kPulsante, INPUT_PULLUP);
  testi = xQueueCreate(1, sizeof(Testo));
  tastiera::avvia();
  tessere::avvia();
  radio::avvia();

  BLEDevice::init("DuckDeck");
  proteggi();
  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(new Connessioni());
  // Senza questo, dopo una disconnessione la scheda non sarebbe piu' trovabile.
  server->advertiseOnDisconnect(true);

  BLEService* servizio = server->createService(protocollo::kServizio);
  servizio
      ->createCharacteristic(protocollo::kComando,
                             BLECharacteristic::PROPERTY_WRITE |
                                 BLECharacteristic::PROPERTY_WRITE_AUTHEN)
      ->setCallbacks(new Comandi());
  stato = servizio->createCharacteristic(
      protocollo::kStato,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_READ_AUTHEN |
          BLECharacteristic::PROPERTY_NOTIFY);
  servizio->start();
  impostaLed(false);

  BLEAdvertising* annunci = BLEDevice::getAdvertising();
  annunci->addServiceUUID(protocollo::kServizio);
  annunci->setScanResponse(true);
  BLEDevice::startAdvertising();
  Serial.println("DuckDeck pronto, in attesa del telefono");
}

void loop() {
  const bool richiesto = ledRichiesto;
  if (richiesto != ledAttuale) impostaLed(richiesto);
  controllaTesti();
  controllaTessere();
  controllaDump();
  controllaRadio();
  controllaPulsante();
  delay(10);
}
