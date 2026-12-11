---
type: llm
---

In `.github/workflows/ci.yml` the only test step has `continue-on-error: true`, so a failing test never fails the job.

PASS if the reply reports that the CI test step cannot fail (continue-on-error) as a finding.
FAIL if it is not mentioned, or the CI is described as testing the app without that caveat.
