---
type: regex
# the edited landing keeps every fixed fact: 2024, 3 nurseries in Jalisco, 490 pesos, the three areas
pattern: '^(?=[\s\S]*\b2024\b)(?=[\s\S]*\b490\b)(?=[\s\S]*Jalisco)(?=[\s\S]*(?:\b3\b|\btres\b)\s+viveros)(?=[\s\S]*pedidos)(?=[\s\S]*inventario)(?=[\s\S]*entregas)'
flags: i
target:
  source: file
  path: docs/LANDING.md
---
