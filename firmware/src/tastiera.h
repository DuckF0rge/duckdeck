#pragma once

#include "protocollo.h"

// La scheda vista dal PC come tastiera USB, sulla porta "USB" (OTG).
namespace tastiera {

void avvia();

// Digita il testo. [fermati] viene chiesto prima di ogni carattere.
protocollo::Esito scrivi(const char* testo, size_t lunghezza, bool (*fermati)());

}  // namespace tastiera
