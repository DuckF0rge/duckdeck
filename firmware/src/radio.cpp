#include "radio.h"

#include <SPI.h>
#include <SmartRC_CC1101.h>

namespace radio {

namespace {

// SPI condiviso con l'RC522; il CC1101 ha il suo CS e i suoi pin GDO.
constexpr uint8_t kSck = 12;
constexpr uint8_t kMiso = 13;
constexpr uint8_t kMosi = 11;
constexpr uint8_t kCsn = 5;
constexpr uint8_t kGdo0 = 4;
constexpr uint8_t kGdo2 = 6;

SmartRC_CC1101 modulo;

}  // namespace

void avvia() {
  // L'RC522 ha gia' aperto il bus SPI in tessere::avvia(); su ESP32 una seconda
  // SPI.begin verrebbe ignorata, lasciando il CC1101 non inizializzato. Chiudo
  // il bus cosi' la libreria lo riapre davvero con i propri pin.
  SPI.end();
  modulo.setSpiPin(kSck, kMiso, kMosi, kCsn);
  modulo.setGDO(kGdo0, kGdo2);
  modulo.Init();          // reset e configurazione di base del CC1101
  modulo.setMHZ(433.92);  // frequenza dei telecomandi da cancello
}

uint8_t versione() { return modulo.SpiReadStatus(CC1101_VERSION); }

bool presente() {
  const uint8_t v = versione();
  return v != 0x00 && v != 0xff;
}

}  // namespace radio