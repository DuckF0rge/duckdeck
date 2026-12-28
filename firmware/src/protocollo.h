#pragma once

#include <stddef.h>
#include <stdint.h>

// Il linguaggio tra app ed ESP32. Ogni messaggio e' [codice, valore].
// Questi valori devono restare uguali a quelli dell'app.
namespace protocollo {

constexpr char kServizio[] = "e957ef81-1fc9-4bd6-b934-f7b02668b0dc";
constexpr char kComando[] = "65684478-f0fc-47e8-a37d-3ae24c1f0d0b";
constexpr char kStato[] = "47f0a916-e4e5-4086-9920-5f4882b72158";

constexpr uint8_t kLed = 0x01;

// Legge un comando per il LED. Restituisce false se il messaggio non e'
// esattamente quello previsto: tutto cio' che arriva via radio va controllato.
inline bool leggiLed(const uint8_t* dati, size_t lunghezza, bool& acceso) {
  if (dati == nullptr || lunghezza != 2) return false;
  if (dati[0] != kLed || dati[1] > 1) return false;
  acceso = dati[1] == 1;
  return true;
}

}  // namespace protocollo
