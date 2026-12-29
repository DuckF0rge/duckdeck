#include "tessere.h"

#include <Arduino.h>
#include <MFRC522.h>
#include <SPI.h>

namespace tessere {

namespace {

constexpr uint8_t kSs = 10;
constexpr uint8_t kMosi = 11;
constexpr uint8_t kSck = 12;
constexpr uint8_t kMiso = 13;
constexpr uint8_t kRst = 14;

MFRC522 lettore(kSs, kRst);

}  // namespace

void avvia() { SPI.begin(kSck, kMiso, kMosi, kSs); }

bool accendi() {
  // Ogni volta da capo, cosi' funziona anche se lo si collega dopo.
  lettore.PCD_Init();
  const uint8_t versione = lettore.PCD_ReadRegister(MFRC522::VersionReg);
  return versione != 0x00 && versione != 0xff;
}

void spegni() { lettore.PCD_AntennaOff(); }

bool cerca(Tessera& t) {
  byte lunghezza = sizeof(t.atqa);
  if (lettore.PICC_WakeupA(t.atqa, &lunghezza) != MFRC522::STATUS_OK) return false;
  MFRC522::Uid uid = {};
  if (lettore.PICC_Select(&uid) != MFRC522::STATUS_OK) return false;
  if (uid.size > sizeof(t.uid)) return false;
  t.sak = uid.sak;
  t.lunghezzaUid = uid.size;
  memcpy(t.uid, uid.uidByte, uid.size);
  return true;
}

}  // namespace tessere
