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

constexpr uint8_t kBlocchiPerSettore = 4;

// Il contenuto di un settore, se una chiave nota lo apre.
struct SettoreLetto {
  uint8_t keyType;   // 0 = chiave A, 1 = chiave B
  uint8_t keyIndex;  // quale chiave del dizionario ha funzionato
  uint8_t blocchi[kBlocchiPerSettore][16];
};

// Quanti settori ha la tessera, dal suo SAK; 0 se non e' una MIFARE Classic.
uint8_t numeroSettori(uint8_t sak);

// Prova a leggere un settore con le chiavi note.
// Esito: 0 letto, 1 nessuna chiave ha funzionato, 2 errore di lettura.
uint8_t leggiSettore(const Tessera& t, uint8_t settore, SettoreLetto& out);

void avvia();

// Accende il lettore. Restituisce false se non risponde.
bool accendi();
void spegni();

// Chiude una lettura a piu' settori (crittografia e antenna).
void fine();

// Un solo tentativo, dura al massimo qualche decina di millisecondi.
bool cerca(Tessera& t);

}  // namespace tessere
