# The report

To him: short, plain Hebrew, masculine, ordinary hyphen only. No tool names, no line of code. In this order:

1. **The cause**, one sentence, and how sure: "הוכח על המכשיר", "הוכח בקוד, עוד לא נראה על המכשיר", or "השערה חזקה" / "השערה".
2. **What to do**, one line for each thing that is his: replace a supply, press yes on a test, decide on a fix.
3. **What was not tested**, one line.

Then the full report as a file, for whoever fixes it:

```
# <device> - <symptom> - <date and time, local>
Device: model, version it runs, how powered, how connected. Code read at: <commit>

## Symptom
His words. Time line.

## Causes
### 1. <title>   [proven on the device | proven in the code | guess]   severity: blocker / should fix / small
- What happens, step by step
- Evidence: the check, its output, file and line
- What would clear it, and was that tried
- Where the fix belongs (not the fix itself)

## Cleared
Suspect - the check that cleared it

## Changed on the device
Every step that changed something, when, his yes, and is it back as it was. "Nothing" if nothing.

## Not tested
What, why, what it could mean
```

Severity: **blocker** the device is down, cannot come back alone, or could harm data. **Should fix** it recovers, or happens
rarely. **Small** everything else.

A new fault that is now proven belongs in the catalogue of `this-repo.md`: say so and give the ready text. Add it only when
he says yes.
