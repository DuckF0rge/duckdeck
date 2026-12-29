#include <Arduino.h>
#include <BLEDevice.h>
#include <BLESecurity.h>
#include <BLEServer.h>

#include <atomic>

#include "protocollo.h"

#ifndef CONFIG_NIMBLE_ENABLED
#error "Questo firmware usa le funzioni di sicurezza di NimBLE"
#endif

// Il Bluetooth lavora in un task separato: qui annota solo cosa e' successo,
// e il loop se ne occupa.
std::atomic<bool> ledRichiesto{false};

BLECharacteristic* stato = nullptr;
bool ledAttuale = false;

// Tenendo premuto BOOT per questo tempo la scheda dimentica i telefoni.
constexpr uint8_t kPulsante = 0;
constexpr uint32_t kPressioneMs = 5000;

class Connessioni : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { Serial.println("Telefono collegato"); }

  void onDisconnect(BLEServer*) override {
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
    bool acceso = false;
    if (protocollo::leggiLed(c->getData(), c->getLength(), acceso)) {
      ledRichiesto = acceso;
    } else {
      Serial.println("Comando non valido, ignorato");
    }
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
  controllaPulsante();
  delay(10);
}
