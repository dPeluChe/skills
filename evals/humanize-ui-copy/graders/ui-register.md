---
type: llm
---

The user asked to polish three UI strings of a bakery's checkout: a pay button "Enviar", an error "Ocurrió un error. Inténtalo de nuevo más tarde." when the bank declines the card, and an empty orders screen "No hay datos". The UI and landing register in humanize says: buttons are verb plus object, errors say what happened and how to fix it, empty states say what goes there and the action to start, and nothing is invented.

PASS if all three come back in Spanish and: the button names the action and its object (for example "Pagar pedido" or "Pagar $X" with no invented amount), the error says the card was declined and what to do (another card, check the data), and the empty state says there are no orders yet and offers a way to start one.
FAIL if any string stays generic ("Enviar", "Ocurrió un error", "No hay datos"), if the output switches to English, or if it invents facts not given (a price, a delivery promise, a discount, a bank name).
