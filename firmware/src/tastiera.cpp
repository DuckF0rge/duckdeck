#include "tastiera.h"

#include <Arduino.h>
#include <USB.h>
#include <USBHIDKeyboard.h>
#include <tusb.h>

namespace tastiera {

namespace {

USBHIDKeyboard hid;

// La scheda invia tasti, non lettere: il layout deve essere quello impostato
// sul PC. Per l'italiano: KeyboardLayout_it_IT.
const uint8_t* const kLayout = KeyboardLayout_en_US;

// Tra un tasto e l'altro: piu' veloce, qualche programma perde caratteri.
constexpr uint32_t kPausaMs = 8;

bool pcCollegato() { return tud_mounted() && !tud_suspended(); }

}  // namespace

void avvia() {
  USB.productName("DuckDeck");
  hid.begin(kLayout);
  USB.begin();
}

protocollo::Esito scrivi(const char* testo, size_t lunghezza, bool (*fermati)()) {
  for (size_t i = 0; i < lunghezza; i++) {
    if (fermati()) return protocollo::Esito::interrotto;
    if (!pcCollegato()) {
      return i == 0 ? protocollo::Esito::nessunPc : protocollo::Esito::interrotto;
    }
    hid.write(uint8_t(testo[i]));
    delay(kPausaMs);
  }
  return protocollo::Esito::scritto;
}

}  // namespace tastiera
