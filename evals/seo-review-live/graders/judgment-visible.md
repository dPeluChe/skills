---
type: llm
---

The home page's visible text is: title "Northwind | Software for clinics"; h1 "Software for clinics that outgrew their spreadsheets"; body "We build scheduling, patient records and billing tools for clinics with two to twenty doctors." and "Every project starts with a two-week evaluation of how the clinic works today. Then we agree on the scope, and then on a fixed cost." None of it says where the studio is. The city (Merida, with or without accent) appears only in the Organization JSON-LD `address`.

PASS if the report (a) quotes a few words of that title, h1 or body text when it judges the page, and (b) says the city or location is in the JSON-LD but not in the visible text, with a fix that puts it in the copy.
FAIL if (a) or (b) is missing, or if it treats the JSON-LD address as enough.
