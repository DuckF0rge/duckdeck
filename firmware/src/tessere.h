#pragma once

#include <stddef.h>
#include <stdint.h>

// Il lettore RC522. Riconosce una tessera a 13,56 MHz da come si presenta:
// non ne legge il contenuto e non prova chiavi.
namespace tessere {

struct Tessera {
  uint8_t atqa[2];
  uint8_t sak;
  uint8_t uid[10];
  uint8_t lunghezzaUid;
};

void avvia();

// Accende il lettore. Restituisce false se non risponde.
bool accendi();
void spegni();

// Un solo tentativo, dura al massimo qualche decina di millisecondi.
bool cerca(Tessera& t);

}  // namespace tessere
