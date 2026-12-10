---
max_turns: 4
timeout_seconds: 420
allowed_tools: [Read, Skill]
---

pule estos textos de la pantalla de pago de la app de la panaderia, se sienten genericos:

- boton del formulario de pago: "Enviar"
- mensaje cuando la tarjeta no pasa: "Ocurrió un error. Inténtalo de nuevo más tarde."
- pantalla de pedidos cuando el cliente no tiene ninguno: "No hay datos"

contexto: el pago es con tarjeta, el pedido se recoge en la tienda. el error real que devuelve el banco es tarjeta rechazada.
