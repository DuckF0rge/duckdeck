#include <Arduino.h>
#include <BLEDevice.h>
#include <BLEServer.h>

#include <atomic>

#include "protocollo.h"

// Il Bluetooth lavora in un task separato: qui annota solo cosa e' successo,
// e il loop se ne occupa.
std::atomic<bool> ledRichiesto{false};

BLECharacteristic* stato = nullptr;
bool ledAttuale = false;

class Connessioni : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { Serial.println("Telefono collegato"); }

  void onDisconnect(BLEServer*) override {
    Serial.println("Telefono scollegato");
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

void setup() {
  Serial.begin(115200);

  BLEDevice::init("DuckDeck");
  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(new Connessioni());
  // Senza questo, dopo una disconnessione la scheda non sarebbe piu' trovabile.
  server->advertiseOnDisconnect(true);

  BLEService* servizio = server->createService(protocollo::kServizio);
  servizio
      ->createCharacteristic(protocollo::kComando,
                             BLECharacteristic::PROPERTY_WRITE)
      ->setCallbacks(new Comandi());
  stato = servizio->createCharacteristic(
      protocollo::kStato,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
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
  delay(10);
}
