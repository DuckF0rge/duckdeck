#pragma once

// Il modulo radio CC1101 a 433 MHz, per ora solo per verificarne la presenza.
namespace radio {

// Configura i pin (l'SPI e' gia' avviato dal lettore tessere).
void avvia();

// true se il modulo CC1101 risponde sul bus SPI.
bool presente();

}  // namespace radio
