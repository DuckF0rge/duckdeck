#pragma once

#include <stddef.h>
#include <stdint.h>

// Il linguaggio tra app ed ESP32. Ogni messaggio e' un codice seguito dai dati.
// Questi valori devono restare uguali a quelli dell'app.
namespace protocollo {

constexpr char kServizio[] = "e957ef81-1fc9-4bd6-b934-f7b02668b0dc";
constexpr char kComando[] = "65684478-f0fc-47e8-a37d-3ae24c1f0d0b";
constexpr char kStato[] = "47f0a916-e4e5-4086-9920-5f4882b72158";

constexpr uint8_t kLed = 0x01;    // [kLed, 0 o 1]
constexpr uint8_t kTesto = 0x02;  // [kTesto, caratteri...]
constexpr size_t kTestoMax = 200;
constexpr uint8_t kTessera = 0x03;  // [kTessera]
constexpr uint8_t kDump = 0x04;      // [kDump]: leggi tutti i settori
constexpr uint8_t kRadio = 0x05;     // [kRadio]: cerca il modulo CC1101

// La risposta a un testo e' [kTesto, esito].
enum class Esito : uint8_t { scritto = 0, nessunPc = 1, interrotto = 2, rifiutato = 3 };

// La risposta a una lettura e' [kTessera, esito] e, se trovata,
// [atqa alto, atqa basso, sak, numero della tessera...].
enum class Lettura : uint8_t { trovata = 0, nessuna = 1, senzaLettore = 2 };

// Legge un comando per il LED. Restituisce false se il messaggio non e'
// esattamente quello previsto: tutto cio' che arriva via radio va controllato.
inline bool leggiLed(const uint8_t* dati, size_t lunghezza, bool& acceso) {
  if (dati == nullptr || lunghezza != 2) return false;
  if (dati[0] != kLed || dati[1] > 1) return false;
  acceso = dati[1] == 1;
  return true;
}

inline bool eTesto(const uint8_t* dati, size_t lunghezza) {
  return dati != nullptr && lunghezza >= 1 && dati[0] == kTesto;
}

inline bool eLettura(const uint8_t* dati, size_t lunghezza) {
  return dati != nullptr && lunghezza == 1 && dati[0] == kTessera;
}

inline bool eDump(const uint8_t* dati, size_t lunghezza) {
  return dati != nullptr && lunghezza == 1 && dati[0] == kDump;
}

inline bool eRadioCerca(const uint8_t* dati, size_t lunghezza) {
  return dati != nullptr && lunghezza == 1 && dati[0] == kRadio;
}

// Accetta solo caratteri stampabili ASCII, a capo e tabulazione: niente tasti
// speciali o scorciatoie.
inline bool testoValido(const uint8_t* testo, size_t lunghezza) {
  if (testo == nullptr || lunghezza == 0 || lunghezza > kTestoMax) return false;
  for (size_t i = 0; i < lunghezza; i++) {
    const uint8_t c = testo[i];
    if (c != '\n' && c != '\t' && (c < 0x20 || c > 0x7e)) return false;
  }
  return true;
}

}  // namespace protocollo
