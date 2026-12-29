#include "tessere.h"

#include <Arduino.h>
#include <MFRC522.h>
#include <SPI.h>
#include <string.h>

namespace tessere {

namespace {

constexpr uint8_t kSs = 10;
constexpr uint8_t kMosi = 11;
constexpr uint8_t kSck = 12;
constexpr uint8_t kMiso = 13;
constexpr uint8_t kRst = 14;

MFRC522 lettore(kSs, kRst);

// La tessera attualmente selezionata, usata per autenticare i settori.
MFRC522::Uid attuale;

// Chiavi di fabbrica e piu' diffuse. Una MIFARE Classic davvero debole si apre
// con una di queste; se non basta, servirebbe un attacco che l'RC522 non fa.
const uint8_t kDizionario[][MFRC522::MF_KEY_SIZE] = {
    {0xff, 0xff, 0xff, 0xff, 0xff, 0xff},
    {0xa0, 0xa1, 0xa2, 0xa3, 0xa4, 0xa5},
    {0xd3, 0xf7, 0xd3, 0xf7, 0xd3, 0xf7},
    {0x00, 0x00, 0x00, 0x00, 0x00, 0x00},
    {0xb0, 0xb1, 0xb2, 0xb3, 0xb4, 0xb5},
    {0x4d, 0x3a, 0x99, 0xc3, 0x51, 0xdd},
    {0x1a, 0x98, 0x2c, 0x7e, 0x45, 0x9a},
    {0xaa, 0xbb, 0xcc, 0xdd, 0xee, 0xff},
};
constexpr uint8_t kNumChiavi = sizeof(kDizionario) / MFRC522::MF_KEY_SIZE;

// Riseleziona la stessa tessera dopo un'autenticazione fallita, che la lascia
// muta. Aggiorna 'attuale'. Serve solo per provare la chiave successiva.
bool riseleziona(const Tessera& t) {
  lettore.PICC_HaltA();
  lettore.PCD_StopCrypto1();
  uint8_t atqa[2];
  uint8_t len = sizeof(atqa);
  if (lettore.PICC_WakeupA(atqa, &len) != MFRC522::STATUS_OK) return false;
  memset(&attuale, 0, sizeof(attuale));
  if (lettore.PICC_Select(&attuale) != MFRC522::STATUS_OK) return false;
  return attuale.size == t.lunghezzaUid &&
         memcmp(attuale.uidByte, t.uid, attuale.size) == 0;
}

}  // namespace

void avvia() { SPI.begin(kSck, kMiso, kMosi, kSs); }

bool accendi() {
  lettore.PCD_Init();
  // Guadagno dell'antenna al massimo: i moduli RC522 economici leggono molto
  // piu' stabili, soprattutto il primo tentativo dopo l'accensione.
  lettore.PCD_SetAntennaGain(MFRC522::RxGain_48dB);
  delay(10);  // lascia stabilizzare il campo prima della prima lettura
  const uint8_t versione = lettore.PCD_ReadRegister(MFRC522::VersionReg);
  return versione != 0x00 && versione != 0xff;
}

void spegni() { lettore.PCD_AntennaOff(); }

// Fine di una lettura a piu' settori: chiude la sessione crittografica.
void fine() {
  lettore.PICC_HaltA();
  lettore.PCD_StopCrypto1();
  lettore.PCD_AntennaOff();
}

bool cerca(Tessera& t) {
  uint8_t lunghezza = sizeof(t.atqa);
  if (lettore.PICC_WakeupA(t.atqa, &lunghezza) != MFRC522::STATUS_OK) return false;
  memset(&attuale, 0, sizeof(attuale));
  if (lettore.PICC_Select(&attuale) != MFRC522::STATUS_OK) return false;
  if (attuale.size > sizeof(t.uid)) return false;
  t.sak = attuale.sak;
  t.lunghezzaUid = attuale.size;
  memcpy(t.uid, attuale.uidByte, attuale.size);
  return true;
}

uint8_t numeroSettori(uint8_t sak) {
  switch (sak) {
    case 0x09:  // MIFARE Mini
      return 5;
    case 0x08:  // MIFARE Classic 1K
      return 16;
    case 0x18:  // MIFARE Classic 4K: leggiamo solo la prima parte (4 blocchi)
      return 32;
    default:
      return 0;
  }
}

// Prova tutte le chiavi una volta sola. Esito: 0 letto, 1 nessuna chiave, 2
// errore di lettura. La tessera deve essere gia' selezionata.
uint8_t unPasso(const Tessera& t, uint8_t settore, SettoreLetto& out) {
  const uint8_t primo = settore * kBlocchiPerSettore;
  for (uint8_t kt = 0; kt < 2; kt++) {
    const uint8_t comando =
        kt == 0 ? MFRC522::PICC_CMD_MF_AUTH_KEY_A : MFRC522::PICC_CMD_MF_AUTH_KEY_B;
    for (uint8_t ki = 0; ki < kNumChiavi; ki++) {
      MFRC522::MIFARE_Key chiave;
      memcpy(chiave.keyByte, kDizionario[ki], MFRC522::MF_KEY_SIZE);
      if (lettore.PCD_Authenticate(comando, primo, &chiave, &attuale) ==
          MFRC522::STATUS_OK) {
        for (uint8_t b = 0; b < kBlocchiPerSettore; b++) {
          uint8_t buf[18];
          uint8_t sz = sizeof(buf);
          if (lettore.MIFARE_Read(primo + b, buf, &sz) != MFRC522::STATUS_OK) {
            return 2;  // chiave giusta ma lettura fallita
          }
          memcpy(out.blocchi[b], buf, 16);
        }
        out.keyType = kt;
        out.keyIndex = ki;
        return 0;
      }
      // Chiave sbagliata: la tessera si e' bloccata, va riselezionata per
      // provare la prossima. Se sparisce, ci fermiamo.
      if (!riseleziona(t)) return 1;
    }
  }
  return 1;
}

// La tessera deve essere gia' selezionata (da cerca o dal settore precedente).
// Riprova qualche volta: con l'RC522 a volte la chiave giusta non risponde al
// primo colpo, ed e' quello che faceva saltare dei settori a caso.
uint8_t leggiSettore(const Tessera& t, uint8_t settore, SettoreLetto& out) {
  for (uint8_t tentativo = 0; tentativo < 4; tentativo++) {
    const uint8_t esito = unPasso(t, settore, out);
    if (esito != 1) return esito;  // letto, o errore di lettura: inutile insistere
    // Nessuna chiave ha risposto: puo' essere un disturbo. Riprovo se la
    // tessera c'e' ancora.
    if (!riseleziona(t)) return 1;
  }
  return 1;
}

}  // namespace tessere
