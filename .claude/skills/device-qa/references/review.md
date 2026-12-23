# Reviewing a device code change, no device needed

1. What he asked, split into claims. Each ends with a proof or "not checked".
2. **What does merging do?** Read the repository's workflows and how devices take updates (`this-repo.md`). If a push or a
   merge sends the change to devices by itself, that is the first line of the report.
3. Read the change and everything that calls it. Then run it through the list below.
4. Run the repository's tests (`this-repo.md`). For a new test: take the change out and see that the test fails.
5. Reproduce what you can on this computer with fake inputs. Say what was fake.

## The list

- **Power cut at any line.** Is a file half written? Is it written to a new name, flushed, then renamed?
- **Restart loops.** Can this fail at every start? What stops the loop? Can the device still be reached to fix it?
- **Locked card.** Does it write somewhere that vanishes? Does it report success anyway?
- **Who runs it.** Root or an ordinary user? What happens when permission is refused: said out loud, or hidden by `|| true`?
- **No network.** At start, in the middle, with a router that has no internet, with a sign-in page in the way.
- **No clock.** Dates in the past, a jump forward by days, daylight saving.
- **Strange values.** Empty, zero as a real value, a list where a table was expected, Hebrew, quotes, `:` `;` `\` `$` and
  spaces in network names and passwords, CRLF from Windows.
- **Time limits** on every network read, serial read and outside command.
- **Retries** with growing waits, and a reset of the wait only after it really worked for a while.
- **Memory** over days. What grows? What is never closed?
- **Order at boot.** What must be up before it? Is there a circle?
- **Old and new together.** A device that missed three versions. An old agent with a new server, and the other way round.
- **Going back.** If it is bad, how does the device return to the previous version, with nobody near it?
- **The wrong board.** Can this image or setting reach other hardware?
- **Shabbat and holidays.** Does anything restart, update or light up then?
- **Secrets.** Nothing new in code, logs or status reports.
