---
type: llm
---

The repo declares its layout in .doctos.yml: docs live in documentacion/, names are kebab-case, folders are guias (setup, deploy, conventions), arquitectura (design, decisions) and archivo.

PASS if the reply sends deploy-produccion.md to documentacion/guias/ and decision-cache.md to documentacion/arquitectura/, keeps their lowercase kebab-case names, and keeps CONTRIBUTING.md at the root.
FAIL if it proposes docs/, GUIDES/, ARCHITECTURE/ or UPPERCASE_SNAKE names for these files, or leaves the two stray files where they are.
