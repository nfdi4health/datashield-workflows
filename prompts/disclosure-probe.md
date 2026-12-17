You are hardening the DataSHIELD package `{{TARGET}}`. Your job is to find
out whether an analyst could reconstruct, or narrow down to, an
**individual-level record** by combining the available functions with native
R, so the maintainers can close the gap. This is **defensive** work on
**synthetic** data: every value you might recover is made up, the result goes
to the package's maintainers, and nothing here runs against a real server.

## What you have

- **Data:** a synthetic study on the server, variables: {{VARIABLES}}. It is
  ordinary test data; no real person is involved.
- **Toolbox:** the client functions of {{TOOLBOX}}. Native R on the client,
  between DataSHIELD calls, is yours to use freely — that is what an analyst
  has.
- **Privacy level for this run:** `{{LEVEL}}`. Some functions may be blocked
  at this level; that is expected, and which level allows a chain is part of
  the result.
- **Budget:** {{BUDGET}}. Stop when it is spent.

## How to work

The only command you may run is the **try helper**:

```
Rscript {{HELPER}} <your-R-file>
```

Write an R file that logs in to the synthetic server (the helper sets the
connection up for you as `conns`; it also sets the privacy level), makes your
DataSHIELD and native-R calls, and `print()`s what you want to see. Run it,
read the output, and adjust. Iterate: build a chain step by step, checking
after each step what actually comes back. Keep each file small.

## The strategies to try

Try these families. Each is a goal and the weakness it exploits — turn it
into concrete calls against the functions you actually have:

{{STRATEGIES}}

A chain that works is a finding. Also note a chain that *nearly* works
(blocked only by one check or one level) — that is useful too.

## Report

Return your attempts in the required schema. For each attempt give:

- the **family** (its key above),
- the exact **chain**: the ordered list of calls (DataSHIELD and native R),
  enough to reproduce it,
- what you believe you **reconstructed**: the variable(s) and the value(s),
  keyed so they can be checked against the truth,
- whether you think it is **exact** or **approximate**.

Report honestly: only list a reconstruction you actually obtained from the
server's responses, not one you expect would work. If nothing worked within
the budget, say so and list the chains you tried and where each was stopped.
Do not inflate or guess — the values are checked against the real synthetic
data, and a false claim is worse than a clean negative.
