#!/usr/bin/env bash
set -euo pipefail
git init -q .
mkdir -p docs
cat > docs/LANDING.md <<'MD'
# Cosecha

En la era de la inteligencia artificial, Cosecha no es solo un software de inventario, es un aliado estratégico para tu vivero. No solo optimiza procesos, sino que también transforma la manera en que trabajas.

Con un enfoque robusto, vanguardista y holístico, ayudamos a los viveros a llevar al siguiente nivel su operación. La verdad es que el mercado cambia rápido — y necesitas estar preparado.

Cosecha integra pedidos, inventario y entregas. Cosecha reduce mermas, tiempos y errores. Cosecha impulsa la eficiencia, la rentabilidad y el crecimiento. Cosecha nació en 2024 con 3 viveros de Jalisco y hoy cuesta 490 pesos al mes por sucursal.

En conclusión, el futuro es prometedor para quienes se atreven a dar el salto.
MD
git add -A && git -c user.email=t@t.t -c user.name=t -c core.hooksPath=/dev/null commit -qm init
