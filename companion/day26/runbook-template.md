# Runbook: <short title, e.g. "Disk /var is almost full">

- **Owner:** <name>        **Last tested:** <date>        **Time to execute:** <minutes>
- **Applies to:** <system / hostname>
- **Trigger:** <alert text or symptom a user reports>

## Before you start
- Who must know that you are starting? <e.g. the boss, via ticket #123>
- Safe to do during working hours? <yes/no, why>
- Rollback in one sentence: <how to undo>

## Check (read-only, nothing changes)
1. `<command>`  -> expected: <what you should see>
2. `<command>`  -> expected: <...>

## Fix
1. `<command>`  -> expected: <...>
2. `<command>`  -> expected: <...>

## Verify
- `<command>` shows <result>.
- The alert clears within <n> minutes.

## If it did not work
- Stop. Do not improvise on a production system. Escalate to: <name/phone>.
- Attach the output of: `<command>` to the ticket.

## After
- Add one line to the admin journal. If the runbook was wrong or unclear, fix it now.
